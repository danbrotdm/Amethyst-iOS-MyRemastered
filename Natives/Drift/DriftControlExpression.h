#ifndef DRIFT_CONTROL_EXPRESSION_H
#define DRIFT_CONTROL_EXPRESSION_H
#include <math.h>
#include <ctype.h>
#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
typedef struct {double screen_width,screen_height,width,height,margin,preferred_scale,pixel_scale;} DriftControlMetrics;
typedef struct {const char*p;DriftControlMetrics m;unsigned depth;bool ok;} DriftControlParser;
static inline void dc_space(DriftControlParser*s){while(isspace((unsigned char)*s->p))s->p++;}
static inline double dc_sum(DriftControlParser*s);
static inline bool dc_eat(DriftControlParser*s,char c){dc_space(s);if(*s->p!=c)return false;s->p++;return true;}
static inline double dc_atom(DriftControlParser*s){
    dc_space(s);if(++s->depth>32){s->ok=false;s->depth--;return 0;}double v=0;
    if(dc_eat(s,'-'))v=-dc_atom(s);
    else if(dc_eat(s,'+'))v=dc_atom(s);
    else if(dc_eat(s,'(')){v=dc_sum(s);if(!dc_eat(s,')'))s->ok=false;}
    else if(!strncmp(s->p,"px(",3)||!strncmp(s->p,"dp(",3)){bool px=*s->p=='p';s->p+=3;v=dc_sum(s)*(px?s->m.pixel_scale:1.0/s->m.pixel_scale);if(!dc_eat(s,')'))s->ok=false;}
    else if(!strncmp(s->p,"${",2)){
        s->p+=2;const char*start=s->p;while(isalpha((unsigned char)*s->p)||*s->p=='_')s->p++;size_t n=(size_t)(s->p-start);
#define DC_VAR(name,value) (n==sizeof(name)-1&&!memcmp(start,name,n))? (value):
        if(*s->p!='}')s->ok=false;else{s->p++;v=DC_VAR("screen_width",s->m.screen_width) DC_VAR("screen_height",s->m.screen_height) DC_VAR("width",s->m.width) DC_VAR("height",s->m.height) DC_VAR("margin",s->m.margin) DC_VAR("preferred_scale",s->m.preferred_scale) DC_VAR("left",0) DC_VAR("top",0) DC_VAR("right",s->m.screen_width-s->m.width) DC_VAR("bottom",s->m.screen_height-s->m.height) NAN;}
#undef DC_VAR
    }else if(isdigit((unsigned char)*s->p)||*s->p=='.'){
        char*end;v=strtod(s->p,&end);if(end==s->p)s->ok=false;else s->p=end;
    }else s->ok=false;
    if(!isfinite(v)||fabs(v)>1e9)s->ok=false;
    s->depth--;return v;
}
static inline double dc_product(DriftControlParser*s){double v=dc_atom(s);while(s->ok){if(dc_eat(s,'*'))v*=dc_atom(s);else if(dc_eat(s,'/')){double d=dc_atom(s);if(d==0)s->ok=false;else v/=d;}else break;if(!isfinite(v)||fabs(v)>1e9)s->ok=false;}return v;}
static inline double dc_sum(DriftControlParser*s){double v=dc_product(s);while(s->ok){if(dc_eat(s,'+'))v+=dc_product(s);else if(dc_eat(s,'-'))v-=dc_product(s);else break;if(!isfinite(v)||fabs(v)>1e9)s->ok=false;}return v;}
static inline bool DriftControlEvaluate(const char*expr,DriftControlMetrics metrics,double*out){
    if(!expr||strlen(expr)>2048||!out||!(metrics.pixel_scale>0))return false;
    DriftControlParser s={expr,metrics,0,true};double v=dc_sum(&s);dc_space(&s);if(!s.ok||*s.p||!isfinite(v))return false;*out=v;return true;
}
#endif
