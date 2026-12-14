#include "../Natives/PLAirRendererPolicy.h"
#include <assert.h>
#include <stdio.h>

#define FEED(s) airGLFeed(&p, s, sizeof(s)-1)
#define SWAP "[RenderDiag] first eglSwapBuffers OK surface=0x1\n"
#define ATLAS "[Render thread/INFO]: Created: 1024x512 minecraft:textures/atlas/blocks.png-atlas\n"
#define FBO "[Render thread/INFO]: Framebuffer is incomplete: Attachment has zero size.\n"
#define GUI "[Render thread/ERROR]: Couldn't compile vertex shader (minecraft:core/gui): ERROR: 1:1\n"
int main(void) {
    assert(airClassicGL("1.8.9") && airClassicGL("1.16.5") && airClassicGL("1.20.1"));
    assert(airClassicGL("1.21.11") && airClassicGL("25w16a"));
    assert(!airClassicGL("26.4") && !airClassicGL(NULL) && !airClassicGL("1.21.11-fake"));
    assert(!airClassicGL("1.21.") && !airClassicGL("fabric-loader") && !airClassicGL("1.22"));
    for (int first=1; first<=2; ++first) {
        int other=3-first;
        assert(airPickGL(first,0,0,3)==first);
        assert(airPickGL(first,other,0,3)==other);
        assert(airPickGL(first,0,0,other)==other);
        assert(airPickGL(first,0,airFailureMask(-first),3)==other);
        assert(airPickGL(first,0,airFailureMask(-3),3)==0);
        assert((airFailureMask(-3)|first)==3);
        assert(!airPickGL(first,other,0,0));
    }
    const char trace[]=FBO GUI SWAP FBO FBO;
    for(size_t chunk=1;chunk<sizeof trace;++chunk) {
        AirGLProbe p={0};
        AirGLResult r=AirPending;
        for(size_t i=0;i<sizeof(trace)-1;i+=chunk) {
            size_t remain=sizeof(trace)-1-i;
            r=airGLFeed(&p,trace+i,remain<chunk?remain:chunk);
        }
        assert(r==AirBadGUI);
        assert(FEED(ATLAS)==AirPending);
    }
    AirGLProbe p={0};
    assert(FEED(SWAP)==AirPending);
    assert(FEED("[Render thread/INFO]: [CHAT] " GUI)==AirPending);
    assert(FEED(ATLAS)==AirReady);
    p=(AirGLProbe){0};
    assert(FEED(FBO FBO FBO SWAP)==AirPending);
    assert(FEED("java.lang.UnsatisfiedLinkError: /tmp/libjcocoa0123.dylib\n")==AirBadNative);
    p=(AirGLProbe){0};
    assert(FEED("java.lang.IllegalStateException: Failed to initialize GLFW\n")==AirBadContext);
    p=(AirGLProbe){0};
    assert(FEED("java.lang.OutOfMemoryError\n[ForceClose] exit(0)\n")==AirPending);
    assert(FEED("[Server thread/INFO]: GLFW error 65543 OpenGL\n")==AirPending);
    assert(FEED("GLFW error 65543: OpenGL profile unavailable\n")==AirBadContext);
    p=(AirGLProbe){0};
    char giant[8192]; memset(giant,'a',sizeof giant);
    assert(airGLFeed(&p,giant,sizeof giant)==AirPending);
    assert(FEED(GUI FBO FBO FBO)==AirPending);
    puts("Renderer startup replay passed");
}
