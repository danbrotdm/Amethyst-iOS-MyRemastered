#include "DriftServerNBT.h"
#include <string.h>
#define NBT_LIMIT (16u*1024u*1024u)
typedef struct {const unsigned char*b;size_t n,p;unsigned long nodes;} Cursor;
static int advance(Cursor*c,size_t n){if(n>c->n-c->p)return 0;c->p+=n;return 1;}
static int byte(Cursor*c,unsigned*o){if(!advance(c,1))return 0;*o=c->b[c->p-1];return 1;}
static int u16(Cursor*c,unsigned*o){if(!advance(c,2))return 0;*o=(unsigned)c->b[c->p-2]<<8|c->b[c->p-1];return 1;}
static int u32(Cursor*c,uint32_t*o){if(!advance(c,4))return 0;const unsigned char*b=c->b+c->p-4;*o=(uint32_t)b[0]<<24|(uint32_t)b[1]<<16|(uint32_t)b[2]<<8|b[3];return 1;}
static int str(Cursor*c,size_t*start,size_t*length){unsigned n;if(start)*start=c->p;if(!u16(c,&n)||!advance(c,n))return 0;if(length)*length=n+2;return 1;}
static int name(Cursor*c,const char*expected,int*match){unsigned n;if(!u16(c,&n))return 0;*match=n==strlen(expected)&&n<=c->n-c->p&&!memcmp(c->b+c->p,expected,n);return advance(c,n);}
static int skip(Cursor*c,unsigned tag,unsigned depth);
static int compound(Cursor*c,unsigned depth){
    if(depth>32)return 0;
    while(1){unsigned tag;if(!byte(c,&tag))return 0;if(tag==0)return 1;if(!str(c,NULL,NULL)||!skip(c,tag,depth+1))return 0;}
}
static int skip(Cursor*c,unsigned tag,unsigned depth){
    if(depth>32||++c->nodes>1000000)return 0;
    uint32_t count;unsigned child;
    switch(tag){case 1:return advance(c,1);case 2:return advance(c,2);case 3:case 5:return advance(c,4);case 4:case 6:return advance(c,8);
    case 7:case 11:case 12:if(!u32(c,&count)||count>0x7fffffff)return 0;{size_t width=tag==7?1:tag==11?4:8;if(count>(c->n-c->p)/width)return 0;return advance(c,(size_t)count*width);}
    case 8:return str(c,NULL,NULL);
    case 9:if(!byte(c,&child)||!u32(c,&count)||count>1000000||child>12||(!child&&count))return 0;for(uint32_t i=0;i<count;i++)if(!skip(c,child,depth+1))return 0;return 1;
    case 10:return compound(c,depth+1);
    default:return 0;}
}
int DriftServerNBTList(const void*bytes,size_t length,DriftServerList*out){
    if(!bytes||!out||!length||length>NBT_LIMIT)return 0;
    Cursor c={bytes,length,0,0};unsigned root,tag,child;int found=0;DriftServerList l={0};
    if(!byte(&c,&root)||root!=10||!str(&c,NULL,NULL))return 0;
    while(1){int match;if(!byte(&c,&tag))return 0;if(!tag)break;if(!name(&c,"servers",&match))return 0;
        if(match){if(found||tag!=9||!byte(&c,&child)||(child!=10&&child!=0))return 0;l.countOffset=c.p;if(!u32(&c,&l.count)||l.count>10000||(child==0&&l.count))return 0;l.entriesStart=c.p;for(uint32_t i=0;i<l.count;i++)if(!compound(&c,0))return 0;l.entriesEnd=c.p;found=1;}
        else if(!skip(&c,tag,0))return 0;}
    if(!found||c.p!=length)return 0;
    *out=l;return 1;
}
int DriftServerNBTEntryAtOffset(const void*bytes,size_t length,const DriftServerList*list,size_t offset,DriftServerEntry*out){
    if(!bytes||!list||!out||list->entriesStart>list->entriesEnd||list->entriesEnd>length||offset<list->entriesStart||offset>=list->entriesEnd)return 0;
    Cursor c={bytes,list->entriesEnd,offset,0};
    DriftServerEntry e={.start=c.p};
    for(;;){unsigned tag;int isName=0,isIP=0;if(!byte(&c,&tag))return 0;if(!tag)break;
        size_t pos=c.p;if(!name(&c,"name",&isName))return 0;c.p=pos;if(!name(&c,"ip",&isIP))return 0;
        if(isName||isIP){if(tag!=8)return 0;size_t*offset=isName?&e.nameOffset:&e.ipOffset,*n=isName?&e.nameLength:&e.ipLength;if(*n||!str(&c,offset,n))return 0;}else if(!skip(&c,tag,0))return 0;
    }e.end=c.p;if(!e.nameLength||!e.ipLength)return 0;*out=e;return 1;
}

int DriftServerNBTEntryAt(const void*bytes,size_t length,const DriftServerList*list,uint32_t index,DriftServerEntry*out){
    if(!bytes||!list||index>=list->count||list->entriesStart>list->entriesEnd||list->entriesEnd>length)return 0;
    Cursor c={bytes,list->entriesEnd,list->entriesStart,0};for(uint32_t i=0;i<index;i++)if(!compound(&c,0))return 0;
    return DriftServerNBTEntryAtOffset(bytes,length,list,c.p,out);
}
