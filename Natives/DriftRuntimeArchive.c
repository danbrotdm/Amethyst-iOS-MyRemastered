// Strict streaming tar extraction into a private staging directory.  No writes
// through symlinks, traversal, devices, absolute paths, or duplicate files.
// Darwin hides O_NOFOLLOW under strict POSIX feature macros.
#if defined(__APPLE__) && !defined(_DARWIN_C_SOURCE)
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#define _XOPEN_SOURCE 700
#include "DriftRuntimeArchive.h"
#include <sys/stat.h>
#include <sys/types.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#ifndef PATH_MAX
#define PATH_MAX 4096
#endif
#define ENTRY_LIMIT 50000u
#define META_LIMIT 65536u
typedef struct Link {char path[PATH_MAX];char target[PATH_MAX];int hard;struct Link *next;} Link;
static int fail(char *error,size_t n,const char*message){if(n)snprintf(error,n,"%s",message);return 0;}
static int octal(const unsigned char*p,size_t n,uint64_t*v){uint64_t value=0;size_t i=0;while(i<n&&(p[i]==' '||p[i]=='\0'))i++;int any=0;for(;i<n&&p[i]>='0'&&p[i]<='7';i++){if(value>(UINT64_MAX-(p[i]-'0'))/8)return 0;value=value*8+(p[i]-'0');any=1;}for(;i<n;i++)if(p[i]!=' '&&p[i]!='\0')return 0;*v=value;return any;}
static int field(const unsigned char*p,size_t n,char*out,size_t cap){size_t l=0;while(l<n&&p[l])l++;if(l>=cap)return 0;memcpy(out,p,l);out[l]=0;return 1;}
static int clean(const char*input,char*out,int allowEmpty){
    if(!input||input[0]=='/'||input[0]=='\\')return 0;
    size_t used=0;
    for(const char*p=input;*p;){const char*q=strchr(p,'/');size_t n=q?(size_t)(q-p):strlen(p);
        if(n==2&&p[0]=='.'&&p[1]=='.')return 0;
        if(n&&!(n==1&&p[0]=='.')){if(n>255||used+n+2>=PATH_MAX)return 0;for(size_t i=0;i<n;i++)if((unsigned char)p[i]<32||p[i]=='\\'||p[i]==127)return 0;if(used)out[used++]='/';memcpy(out+used,p,n);used+=n;}
        p=q?q+1:p+n;
    }out[used]=0;return used>0||allowEmpty;
}
// Resolve every directory component using no-follow descriptor-relative calls.
static int parent(int root,const char*path,char*leaf,int create){
    char copy[PATH_MAX];strcpy(copy,path);char*last=strrchr(copy,'/');const char*name=last?last+1:copy;if(!*name)return -1;strcpy(leaf,name);if(last)*last=0;
    int fd=dup(root);if(fd<0)return -1;if(!last)return fd;char*save=NULL;
    for(char*p=strtok_r(copy,"/",&save);p;p=strtok_r(NULL,"/",&save)){
        if(create&&mkdirat(fd,p,0755)!=0&&errno!=EEXIST){close(fd);return -1;}
        int next=openat(fd,p,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);close(fd);if(next<0)return -1;fd=next;
    }return fd;
}
static int safeLinkTarget(const char*path,const char*target){
    if(!target||!*target||target[0]=='/'||target[0]=='\\'||strlen(target)>=PATH_MAX)return 0;
    int depth=0;for(const char*p=path;*p;p++)if(*p=='/')depth++;
    for(const char*p=target;*p;){const char*q=strchr(p,'/');size_t n=q?(size_t)(q-p):strlen(p);
        if(n==2&&p[0]=='.'&&p[1]=='.'){if(--depth<0)return 0;}else if(n&&!(n==1&&p[0]=='.'))depth++;
        for(size_t i=0;i<n;i++)if((unsigned char)p[i]<32||p[i]=='\\'||p[i]==127)return 0;
        p=q?q+1:p+n;
    }return 1;
}
static int zeros(const unsigned char*b,size_t n){for(size_t i=0;i<n;i++)if(b[i])return 0;return 1;}
static int readMeta(DriftTarRead read,void*ctx,uint64_t size,char*out){if(size==0||size>=META_LIMIT)return 0;if(!read(ctx,out,(size_t)size))return 0;out[size]=0;unsigned char pad[512];size_t padding=(512-(size%512))%512;return !padding||read(ctx,pad,padding);}
static int pax(char*meta,uint64_t size,char*name,char*link){
    size_t pos=0;while(pos<size){char*end;errno=0;unsigned long len=strtoul(meta+pos,&end,10);
        if(errno||end==meta+pos||*end!=' '||len==0||len>size-pos||len<=(size_t)(end-(meta+pos))+2||meta[pos+len-1]!='\n')return 0;
        char*kv=end+1;char*eq=memchr(kv,'=',(meta+pos+len-1)-kv);if(!eq)return 0;
        size_t key=(size_t)(eq-kv),vl=(size_t)((meta+pos+len-1)-(eq+1));
        if((key==4&&!memcmp(kv,"path",4))||(key==8&&!memcmp(kv,"linkpath",8))){if(vl>=PATH_MAX||memchr(eq+1,0,vl))return 0;char*dest=key==4?name:link;memcpy(dest,eq+1,vl);dest[vl]=0;}
        else if(key==4&&!memcmp(kv,"size",4))return 0; // never let extended records bypass the byte limit
        pos+=len;
    }return 1;
}
int DriftExtractRuntimeTar(const char*staging,DriftTarRead read,DriftTarCancelled cancelled,void*ctx,uint64_t maxBytes,char*error,size_t errorSize){
    if(!staging||!read||!maxBytes)return fail(error,errorSize,"Invalid archive reader");
    int root=open(staging,O_RDONLY|O_DIRECTORY|O_NOFOLLOW);if(root<0)return fail(error,errorSize,"Cannot open private runtime staging directory");
    char prefix[PATH_MAX];if(!realpath(staging,prefix)){close(root);return fail(error,errorSize,"Cannot resolve runtime staging");}
    unsigned char b[512],buf[65536];char nameOverride[PATH_MAX]={0},linkOverride[PATH_MAX]={0};Link*links=NULL,*tail=NULL;uint64_t bytes=0;unsigned entries=0,linkCount=0;int ok=0;
    const char*msg="Truncated or malformed tar archive";
    for(;;){
        if(cancelled&&cancelled(ctx)){msg="Runtime import cancelled";goto done;}
        if(!read(ctx,b,sizeof b))goto done;
        if(zeros(b,sizeof b)){if(!read(ctx,b,sizeof b)||!zeros(b,sizeof b))goto done;break;}
        uint64_t checksum,actual=0,size,mode;
        if(!octal(b+148,8,&checksum)||!octal(b+124,12,&size)||!octal(b+100,8,&mode))goto done;
        for(unsigned i=0;i<512;i++)actual+=(i>=148&&i<156)?32:b[i];
        if(checksum!=actual)goto done;
        if(++entries>ENTRY_LIMIT||size>maxBytes-bytes){msg="Runtime archive exceeds extraction limit";goto done;}bytes+=size;
        char type=(char)b[156];
        if(type=='L'||type=='K'||type=='x'||type=='g'){
            char*meta=malloc(META_LIMIT);if(!meta){msg="Out of memory";goto done;}
            int valid=readMeta(read,ctx,size,meta);
            if(valid&&(type=='L'||type=='K')){size_t n=strnlen(meta,(size_t)size);if(n&&meta[n-1]=='\n')meta[--n]=0;if(n>=PATH_MAX||!n)valid=0;else strcpy(type=='L'?nameOverride:linkOverride,meta);}
            else if(valid&&type=='x')valid=pax(meta,size,nameOverride,linkOverride);
            else if(valid&&type=='g'){char n[PATH_MAX]={0},l[PATH_MAX]={0};valid=pax(meta,size,n,l)&&!n[0]&&!l[0];}
            free(meta);if(!valid){msg="Unsupported or invalid extended archive header";goto done;}continue;
        }
        char raw[PATH_MAX],shortName[101],pfx[156],path[PATH_MAX],leaf[256],target[PATH_MAX];
        if(!field(b,100,shortName,sizeof shortName)||!field(b+345,155,pfx,sizeof pfx)||!field(b+157,100,target,sizeof target))goto done;
        if(nameOverride[0])strcpy(raw,nameOverride);else if(!memcmp(b+257,"ustar",5)&&pfx[0])snprintf(raw,sizeof raw,"%s/%s",pfx,shortName);else strcpy(raw,shortName);
        if(linkOverride[0])strcpy(target,linkOverride);
        nameOverride[0]=linkOverride[0]=0;
        if(!clean(raw,path,type=='5')){msg="Archive contains an unsafe path";goto done;}
        if(!path[0]){if(size)goto done;continue;}
        int fd=parent(root,path,leaf,1);if(fd<0){msg="Unsafe archive directory";goto done;}
        if(type=='5'){int good=size==0&&(mkdirat(fd,leaf,0755)==0||errno==EEXIST);int d=good?openat(fd,leaf,O_RDONLY|O_DIRECTORY|O_NOFOLLOW):-1;close(fd);if(d<0){msg="Invalid archive directory";goto done;}close(d);continue;}
        if(type=='2'||type=='1'){
            close(fd);char normalized[PATH_MAX];if(size|| (type=='2'?!safeLinkTarget(path,target):!clean(target,normalized,0))){msg="Unsafe archive link";goto done;}
            if(++linkCount>4096){msg="Too many archive links";goto done;}Link*l=calloc(1,sizeof *l);if(!l){msg="Out of memory";goto done;}strcpy(l->path,path);strcpy(l->target,type=='1'?normalized:target);l->hard=type=='1';if(tail)tail->next=l;else links=l;tail=l;continue;
        }
        if(type!='0'&&type!='\0'){close(fd);msg="Unsupported tar entry type";goto done;}
        int out=openat(fd,leaf,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0644|(mode&0111));close(fd);
        if(out<0){msg="Archive has a duplicate or unsafe file";goto done;}
        uint64_t remain=size;
        while(remain){size_t n=remain>sizeof buf?sizeof buf:(size_t)remain;if((cancelled&&cancelled(ctx))||!read(ctx,buf,n)){close(out);msg="Cancelled or truncated runtime file";goto done;}size_t off=0;while(off<n){ssize_t written=write(out,buf+off,n-off);if(written<=0){if(errno==EINTR)continue;close(out);msg="Runtime file write failed";goto done;}off+=(size_t)written;}remain-=n;}
        if(close(out)!=0){msg="Runtime file close failed";goto done;}
        size_t pad=(512-(size%512))%512;if(pad&&!read(ctx,b,pad))goto done;
    }
    if(nameOverride[0]||linkOverride[0])goto done;
    for(Link*l=links;l;l=l->next){if(cancelled&&cancelled(ctx)){msg="Cancelled";goto done;}char leaf[256];int fd=parent(root,l->path,leaf,0);if(fd<0){msg="Invalid link parent";goto done;}
        int status=-1;
        if(l->hard){char oldLeaf[256];int from=parent(root,l->target,oldLeaf,0);struct stat st;if(from>=0){if(fstatat(from,oldLeaf,&st,AT_SYMLINK_NOFOLLOW)==0&&S_ISREG(st.st_mode))status=linkat(from,oldLeaf,fd,leaf,0);close(from);}}
        else status=symlinkat(l->target,fd,leaf);
        close(fd);if(status!=0){msg="Invalid or duplicate archive link";goto done;}}
    for(Link*l=links;l;l=l->next)if(!l->hard){char full[PATH_MAX],resolved[PATH_MAX];int count=snprintf(full,sizeof full,"%s/%s",prefix,l->path);size_t n=strlen(prefix);if(count<0||(size_t)count>=sizeof full||!realpath(full,resolved)||strncmp(resolved,prefix,n)||!(resolved[n]=='/'||resolved[n]=='\0')){msg="Archive link escapes staging or is broken";goto done;}}
    ok=1;
done:
    close(root);while(links){Link*n=links->next;free(links);links=n;}return ok?1:fail(error,errorSize,msg);
}
