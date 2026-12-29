#import "DriftRouteStack.h"
@interface DriftRouteStack ()
@property(nonatomic,weak) DriftShellViewController *shell;
@property(nonatomic,strong) NSArray<NSMutableArray<UIViewController *> *> *stacks;
@end
@implementation DriftRouteStack
- (instancetype)initWithShell:(DriftShellViewController *)shell roots:(NSArray<UIViewController *> *)roots{
    NSParameterAssert(roots.count==5&&shell);BOOL replace=shell.allDestinationsRegistered;
    if((self=[super init])){
        _shell=shell;NSMutableArray *stacks=[NSMutableArray array];
        for(NSUInteger i=0;i<roots.count;i++){UIViewController *root=roots[i];if(replace){if(![shell replaceDestination:root atIndex:i])return nil;}else [shell registerDestination:root atIndex:i];[stacks addObject:[NSMutableArray arrayWithObject:root]];}
        _stacks=stacks.copy;
    }return self;
}
- (NSMutableArray *)stack:(NSInteger)index{return index>=0&&index<self.stacks.count?self.stacks[index]:nil;}
- (UIViewController *)topOfTab:(NSInteger)index{return [self stack:index].lastObject;}
- (BOOL)push:(UIViewController *)controller tab:(NSInteger)index{
    NSMutableArray *stack=[self stack:index];if(!stack||!controller||controller.parentViewController)return NO;
    for(NSArray *routes in self.stacks)if([routes containsObject:controller])return NO;
    [stack addObject:controller];if(![self.shell replaceDestination:controller atIndex:index]){[stack removeLastObject];return NO;}return self.shell.selectedIndex==index||[self.shell selectDestination:index];
}
- (BOOL)popTab:(NSInteger)index{
    NSMutableArray *stack=[self stack:index];if(stack.count<=1)return NO;
    UIViewController *removed=stack.lastObject,*prev=stack[stack.count-2];[stack removeLastObject];if(![self.shell replaceDestination:prev atIndex:index]){[stack addObject:removed];return NO;}return self.shell.selectedIndex==index||[self.shell selectDestination:index];
}
- (BOOL)resetTab:(NSInteger)index{
    NSMutableArray *stack=[self stack:index];if(!stack.count)return NO;
    if(stack.count>1){UIViewController *root=stack.firstObject;NSArray *old=stack.copy;[stack removeObjectsInRange:NSMakeRange(1,stack.count-1)];if(![self.shell replaceDestination:root atIndex:index]){[stack setArray:old];return NO;}}
    return self.shell.selectedIndex==index||[self.shell selectDestination:index];
}
@end
