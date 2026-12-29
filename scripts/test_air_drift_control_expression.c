#include "../Natives/Drift/DriftControlExpression.h"
#include <assert.h>
int main(void){
    DriftControlMetrics m={2400,1170,150,120,6,101,3};double v;
    assert(DriftControlEvaluate("0.9 * ${screen_width} - ${width}",m,&v)&&fabs(v-2010)<.001);
    assert(DriftControlEvaluate("${right} - px(10) + dp(6)",m,&v)&&fabs(v-2222)<.001);
    assert(DriftControlEvaluate("(px(50.0) / 100.0 * ${preferred_scale}) + ${margin}",m,&v)&&fabs(v-157.5)<.001);
    assert(!DriftControlEvaluate("FUNCTION(SELF,'anything')",m,&v));
    assert(!DriftControlEvaluate("1/0",m,&v));
    assert(!DriftControlEvaluate("${unknown}",m,&v));
    assert(!DriftControlEvaluate("1 +",m,&v));
    assert(!DriftControlEvaluate("((((((((((((((((((((((((((((((((((((1))))))))))))))))))))))))))))))))))))",m,&v));
    return 0;
}
