#include "DriftRuntimeXZ.h"
#include "DriftRuntimeArchive.h"
#include <lzma.h>
#include <stdio.h>
#include <string.h>
typedef struct {FILE *file;lzma_stream stream;unsigned char input[65536];int eof,ended,failed;uint64_t reported;DriftRuntimeProgress progress;DriftRuntimeCancel cancel;void*ctx;} Reader;
static int stopped(void*context){Reader*r=context;return r->cancel&&r->cancel(r->ctx);}
static size_t decode(Reader*r,void*out,size_t length){
    r->stream.next_out=out;r->stream.avail_out=length;
    while(r->stream.avail_out&&!r->ended&&!r->failed){
        if(stopped(r)){r->failed=1;break;}
        if(!r->stream.avail_in&&!r->eof){size_t n=fread(r->input,1,sizeof r->input,r->file);if(ferror(r->file)){r->failed=1;break;}r->eof=feof(r->file)!=0;r->stream.next_in=r->input;r->stream.avail_in=n;}
        uint64_t in=r->stream.total_in,outBefore=r->stream.total_out;
        lzma_ret status=lzma_code(&r->stream,r->eof?LZMA_FINISH:LZMA_RUN);
        if(r->progress&&(r->stream.total_in-r->reported>=2*1024*1024||status==LZMA_STREAM_END)){r->reported=r->stream.total_in;r->progress(r->ctx,r->reported);}
        if(status==LZMA_STREAM_END)r->ended=1;
        else if(status!=LZMA_OK||(r->eof&&in==r->stream.total_in&&outBefore==r->stream.total_out))r->failed=1;
    }
    return length-r->stream.avail_out;
}
static int exact(void*context,void*out,size_t length){Reader*r=context;return decode(r,out,length)==length&&!r->failed;}
int DriftExtractRuntimeXZ(const char*source,const char*staging,uint64_t maxBytes,DriftRuntimeProgress progress,DriftRuntimeCancel cancel,void*context,char*error,size_t errorSize){
    Reader r={.stream=LZMA_STREAM_INIT,.progress=progress,.cancel=cancel,.ctx=context};r.file=fopen(source,"rb");
    if(!r.file){if(errorSize)snprintf(error,errorSize,"Cannot read runtime archive");return 0;}
    lzma_ret start=lzma_stream_decoder(&r.stream,128ULL*1024*1024,LZMA_CONCATENATED);
    if(start!=LZMA_OK){fclose(r.file);if(errorSize)snprintf(error,errorSize,"Cannot initialize XZ decoder");return 0;}
    int ok=DriftExtractRuntimeTar(staging,exact,stopped,&r,maxBytes,error,errorSize);
    if(ok){ // Verify the actual XZ end/checksum, not merely the tar end marker.
        unsigned char padding[8192];uint64_t total=0;
        while(!r.ended&&!r.failed){size_t n=decode(&r,padding,sizeof padding);total+=n;if(total>16ULL*1024*1024){ok=0;break;}for(size_t i=0;i<n;i++)if(padding[i]){ok=0;break;}if(!ok)break;}
        if(!r.ended||r.failed||stopped(&r))ok=0;
        if(!ok&&errorSize)snprintf(error,errorSize,"Invalid, truncated, or cancelled XZ stream");
    }
    lzma_end(&r.stream);fclose(r.file);return ok;
}
