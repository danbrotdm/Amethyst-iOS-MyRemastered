#pragma once
#import <UIKit/UIKit.h>

// A drag starting on a button or segment must still be able to scroll.
@interface AirFilterScroll : UIScrollView
@end
@interface AirResultTable : UITableView
@end
@interface AirInstanceList : UICollectionView
@end

static inline void AirLayoutInstallerHeader(UITableView *table, UIView *panel, UIStackView *stack,
                                            UIView *descriptionView, CGFloat width, CGFloat detail) {
    CGFloat filters = 16;
    NSUInteger rows = 0;
    for (UIView *row in stack.arrangedSubviews) {
        if (!row.hidden) rows++;
    }
    if (rows) filters += rows * 44 + (rows - 1) * stack.spacing;
    CGFloat height = filters + 12 + detail;
    UIView *header = table.tableHeaderView;
    BOOL install = !header;
    if (install) {
        header = [[UIView alloc] init];
        [header addSubview:panel];
        [header addSubview:descriptionView];
    }
    BOOL resize = install || fabs(CGRectGetHeight(header.frame) - height) >= 0.5;
    panel.frame = CGRectMake(8, 6, width - 16, filters);
    descriptionView.frame = CGRectMake(0, filters + 12, width, detail);
    if (resize) {
        header.frame = CGRectMake(0, 0, width, height);
        table.tableHeaderView = header;
    }
}
