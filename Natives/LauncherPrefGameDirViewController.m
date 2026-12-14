#import "LauncherNavigationController.h"
#import "LauncherPreferences.h"
#import "LauncherPrefGameDirViewController.h"
#import "BackgroundManager.h"
#import "NSFileManager+NRFileManager.h"
#import "PLProfiles.h"
#import "ios_uikit_bridge.h"
#import "utils.h"
#import "DownloadTaskManager.h"
#include <stdio.h>
#include <errno.h>
#include <string.h>

@interface LauncherPrefGameDirViewController ()<UITextFieldDelegate>
@property(nonatomic) NSMutableArray *array;
@property(nonatomic, weak) UITextField *footerField;
@end

@implementation LauncherPrefGameDirViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self setTitle:localize(@"preference.title.game_directory", nil)];

    self.array = [[NSMutableArray alloc] init];
    [self.array addObject:@"default"];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.tableView.sectionFooterHeight = 50;

    NSString *path = [NSString stringWithFormat:@"%s/instances", getenv("POJAV_HOME")];

    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray *files = [fm contentsOfDirectoryAtPath:path error:nil];
    for (NSString *file in files) {
        NSDictionary *attributes = [fm attributesOfItemAtPath:[path stringByAppendingPathComponent:file] error:nil];
        if ([attributes[NSFileType] isEqualToString:NSFileTypeDirectory] && ![file isEqualToString:@"default"]) {
            [self.array addObject:file];
        }
    }

    // 适配自定义启动器背景：将当前视图控制器透明化，让全局背景（图片/视频）能够透出显示。
    // 放在 tableView 重新创建之后调用，确保 makeViewControllerTransparent 处理的是最终的 tableView。
    [[BackgroundManager sharedManager] makeViewControllerTransparent:self];

    // 监听背景 UI 效果变化通知：当用户在背景设置中切换毛玻璃/半透明或调整透明度时，
    // 重新调用 makeViewControllerTransparent 以应用最新的视觉效果，保证背景始终正确透出。
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reapplyBackgroundEffect)
                                                 name:@"BackgroundUIEffectChanged"
                                               object:nil];
}

- (BOOL)canChangeGameDirectories {
    if (getenv("DEMO_LOCK")) return NO;
    DownloadTaskManager *manager = [DownloadTaskManager sharedManager];
    if (AmeGameLandscapeLockActive() || [manager hasActiveTasks] ||
        [manager hasTasksInStates:@[@(DownloadTaskStatePaused)]]) {
        showDialog(localize(@"Error", nil), @"Finish or cancel active and paused downloads and game launches before changing instances.");
        return NO;
    }
    return YES;
}

- (BOOL)changeSelectionTo:(NSString *)name {
    if (![self canChangeGameDirectories]) return NO;
    const char *gameDir = getenv("POJAV_GAME_DIR");
    const char *home = getenv("POJAV_HOME");
    if (!gameDir || !home || !name.length) return NO;

    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *multidirPath = [NSString stringWithFormat:@"%s/instances/%@", home, name];
    NSString *lasmPath = @(gameDir);
    NSError *error = nil;
    if ([name isEqualToString:@"default"] &&
        ![fm createDirectoryAtPath:multidirPath withIntermediateDirectories:YES attributes:nil error:&error]) {
        showDialog(localize(@"Error", nil), error.localizedDescription);
        return NO;
    }
    if (![[fm attributesOfItemAtPath:multidirPath error:nil][NSFileType] isEqualToString:NSFileTypeDirectory]) {
        showDialog(localize(@"Error", nil), @"The selected instance folder does not exist or is not a directory.");
        return NO;
    }
    // Never remove a real folder or replace a regular file at the instance link.
    NSDictionary *oldAttributes = [fm attributesOfItemAtPath:lasmPath error:nil];
    if (oldAttributes && ![oldAttributes[NSFileType] isEqualToString:NSFileTypeSymbolicLink]) {
        showDialog(localize(@"Error", nil), @"The instance link is not a symbolic link. Existing files were left untouched.");
        return NO;
    }
    NSString *tempPath = [lasmPath.stringByDeletingLastPathComponent stringByAppendingPathComponent:
                          [@".air-instance-link-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    if (![fm createSymbolicLinkAtPath:tempPath withDestinationPath:multidirPath error:&error]) {
        showDialog(localize(@"Error", nil), error.localizedDescription);
        return NO;
    }
    NSString *oldCwd = fm.currentDirectoryPath;
    if (![fm changeCurrentDirectoryPath:multidirPath]) {
        [fm removeItemAtPath:tempPath error:nil];
        showDialog(localize(@"Error", nil), @"Could not open the selected instance directory.");
        return NO;
    }
    // rename swaps the sibling symbolic link atomically; failure preserves the old link.
    if (rename(tempPath.fileSystemRepresentation, lasmPath.fileSystemRepresentation) != 0) {
        int savedErrno = errno;
        if (oldCwd) [fm changeCurrentDirectoryPath:oldCwd];
        [fm removeItemAtPath:tempPath error:nil];
        showDialog(localize(@"Error", nil), [NSString stringWithUTF8String:strerror(savedErrno)]);
        return NO;
    }
    setPrefObject(@"general.game_directory", name);
    // 切换 pref.instancePath 到新目录的 launcher_preferences.plist
    // （内部会基于 POJAV_GAME_DIR 重新计算，已修复之前需重启启动器的 bug）
    toggleIsolatedPref(NO);

    // 刷新 PLProfiles 缓存，确保后续读取的是新游戏目录的 launcher_profiles.json
    [PLProfiles updateCurrent];

    // 尝试直接调用 reloadProfileList，如果 navigationController 响应该选择器
    if ([self.navigationController respondsToSelector:@selector(reloadProfileList)]) {
        [self.navigationController performSelector:@selector(reloadProfileList)];
    } else {
        // 否则发送通知
        [[NSNotificationCenter defaultCenter] postNotificationName:@"ReloadProfileList" object:nil];
    }

    // 发送通知刷新版本配置和编辑 profile 界面
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SelectedProfileChanged" object:nil];
    return YES;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.array.count;
}

- (UITableViewCell *)tableView:(nonnull UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    UITextField *view;
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"cell"];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"cell"];
        view = [[UITextField alloc] initWithFrame:CGRectMake(20, 10, (cell.bounds.size.width-40)/2, cell.bounds.size.height-20)];
        [view addTarget:view action:@selector(resignFirstResponder) forControlEvents:UIControlEventEditingDidEndOnExit];
        view.autocorrectionType = UITextAutocorrectionTypeNo;
        view.autocapitalizationType = UITextAutocapitalizationTypeNone;
        view.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        view.delegate = self;
        view.returnKeyType = UIReturnKeyDone;
        view.userInteractionEnabled = indexPath.row != 0;
        [cell.contentView addSubview:view];
        cell.detailTextLabel.text = @"...";
    }
    view = cell.contentView.subviews.firstObject;
    NSString *name = [self.array[indexPath.row] copy];
    view.userInteractionEnabled = indexPath.row != 0;
    view.placeholder = name;
    view.text = name;
    cell.detailTextLabel.text = @"...";
    cell.textLabel.hidden = YES;
    cell.textLabel.text = view.text;

    // Calculate the size for the bound name, not a mutable row index.
    NSString *directory = [NSString stringWithFormat:@"%s/instances/%@", getenv("POJAV_HOME"), name];
    __weak UITableViewCell *weakCell = cell;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        unsigned long long folderSize = 0;
        [NSFileManager.defaultManager nr_getAllocatedSize:&folderSize ofDirectoryAtURL:[NSURL fileURLWithPath:directory] error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            UITableViewCell *boundCell = weakCell;
            if (![boundCell.textLabel.text isEqualToString:name]) return;
            boundCell.detailTextLabel.text = [NSByteCountFormatter stringFromByteCount:folderSize countStyle:NSByteCountFormatterCountStyleMemory];
        });
    });

    if ([getPrefObject(@"general.game_directory") isEqualToString:self.array[indexPath.row]]) {
        cell.accessoryType = UITableViewCellAccessoryCheckmark;
    } else {
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    
    return cell;
}

- (UIView *)tableView:(UITableView *)tableView 
viewForFooterInSection:(NSInteger)section
{
    UITextField *view = [[UITextField alloc] init];
    [view addTarget:view action:@selector(resignFirstResponder) forControlEvents:UIControlEventEditingDidEndOnExit];
    view.autocorrectionType = UITextAutocorrectionTypeNo;
    view.autocapitalizationType = UITextAutocapitalizationTypeNone;
    view.delegate = self;
    self.footerField = view;
    view.placeholder = localize(@"preference.multidir.add_directory", nil);
    view.returnKeyType = UIReturnKeyDone;
    return view;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row < self.array.count) [self changeSelectionTo:self.array[indexPath.row]];
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    [tableView reloadData];
}

- (id)createOpenScheme:(NSString *)scheme at:(NSString *)directory {
    return ^(UIAction *action) {
        [UIApplication.sharedApplication
            openURL:[NSURL URLWithString:[NSString stringWithFormat:@"%@://%@", scheme, directory]]
            options:@{} completionHandler:nil];
    };
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath point:(CGPoint)point 
{
    NSArray *menuItems;
    NSMutableArray *openItems = [[NSMutableArray alloc] init];

    if (indexPath.row >= self.array.count) return nil;
    NSString *name = [self.array[indexPath.row] copy];
    NSString *directory = [NSString stringWithFormat:@"%s/instances/%@", getenv("POJAV_HOME"), name];
    NSDictionary *apps = @{
        @"shareddocuments": @"Files",
        @"filza": @"Filza",
        @"santander": @"Santander",
    };
    for (NSString *key in apps.allKeys) {
        NSString *url = [NSString stringWithFormat:@"%@://", key];
        if ([UIApplication.sharedApplication canOpenURL:[NSURL URLWithString:url]]) {
            [openItems addObject:[UIAction
                actionWithTitle:apps[key]
                image:nil
                identifier:nil
                handler:[self createOpenScheme:key at:directory]]];
        }
    }
    UIMenu *open = [UIMenu
        menuWithTitle:@""
        image:nil
        identifier:nil
        options:UIMenuOptionsDisplayInline
        children:openItems];

    if (indexPath.row == 0) {
        // You can't delete or rename the default instance, though there will be a reset action (TODO)
        menuItems = @[open];
    } else {
        UIAction *rename = [UIAction
            actionWithTitle:localize(@"launcher.pref.gamedir.rename", nil)  // ★ [AUDIT-DECIDE] A-11：English 字面量当 key → 新增键
            image:[UIImage systemImageNamed:@"pencil"]
            identifier:nil
            handler:^(UIAction *action) {
                NSUInteger row = [self.array indexOfObject:name];
                if (row == NSNotFound || ![self canChangeGameDirectories]) return;
                UITableViewCell *view = [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
                [view.contentView.subviews.firstObject becomeFirstResponder];
            }
        ];

        UIAction *delete = [UIAction
            actionWithTitle:localize(@"Delete", nil)
            image:[UIImage systemImageNamed:@"trash"]
            identifier:nil
            handler:^(UIAction *action) {
                NSUInteger row = [self.array indexOfObject:name];
                if (row != NSNotFound) [self actionDeleteAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
            }
        ];
        delete.attributes = UIMenuElementAttributesDestructive;

        menuItems = @[open, rename, delete];
    }

    return [UIContextMenuConfiguration
        configurationWithIdentifier:nil
        previewProvider:nil
        actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggestedActions) {
            return [UIMenu menuWithTitle:name children:menuItems];
        }
    ];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        [self actionDeleteAtIndexPath:indexPath];
    }
}

- (UITableViewCellEditingStyle)tableView:(UITableView *)tableView editingStyleForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.row == 0) {
        // TODO: Reset action?
        return UITableViewCellEditingStyleNone;
    } else {
        return UITableViewCellEditingStyleDelete;
    }
}

- (void)actionDeleteAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.row == 0 || indexPath.row >= self.array.count || ![self canChangeGameDirectories]) return;
    NSString *name = [self.array[indexPath.row] copy];
    UIView *view = [self.tableView cellForRowAtIndexPath:indexPath] ?: (UIView *)self.tableView;
    NSString *title = localize(@"preference.title.confirm", nil);
    NSString *message = [NSString stringWithFormat:localize(@"preference.title.confirm.delete_game_directory", nil), name];
    UIAlertController *confirmAlert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleActionSheet];
    confirmAlert.popoverPresentationController.sourceView = view;
    confirmAlert.popoverPresentationController.sourceRect = view.bounds;
    UIAlertAction *ok = [UIAlertAction actionWithTitle:localize(@"OK", nil) style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        NSUInteger row = [self.array indexOfObject:name];
        if (row == NSNotFound || row == 0 || ![self canChangeGameDirectories]) return;
        if ([getPrefObject(@"general.game_directory") isEqualToString:name] &&
            ![self changeSelectionTo:@"default"]) return;
        NSString *directory = [NSString stringWithFormat:@"%s/instances/%@", getenv("POJAV_HOME"), name];
        NSError *error = nil;
        if ([NSFileManager.defaultManager removeItemAtPath:directory error:&error]) {
            [self.array removeObjectAtIndex:row];
            [self.tableView reloadData];
        } else {
            showDialog(localize(@"Error", nil), error.localizedDescription);
        }
    }];
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:localize(@"Cancel", nil) style:UIAlertActionStyleCancel handler:nil];
    [confirmAlert addAction:cancel];
    [confirmAlert addAction:ok];
    [self presentViewController:confirmAlert animated:YES completion:nil];
}

- (void) dismissModalViewController {
    dismissModalViewController(self);
}

#pragma mark UITextField

- (void)textFieldDidEndEditing:(UITextField *)sender {
    BOOL isFooterView = sender == self.footerField;
    NSString *name = [sender.text copy];
    NSString *previous = [sender.placeholder copy];
    if (!name.length || [name isEqualToString:previous]) {
        sender.text = isFooterView ? @"" : previous;
        return;
    }
    NSUInteger row = isFooterView ? NSNotFound : [self.array indexOfObject:previous];
    if ((!isFooterView && (row == NSNotFound || row == 0)) || ![self canChangeGameDirectories]) {
        sender.text = isFooterView ? @"" : previous;
        return;
    }
    if ([name containsString:@"/"] || [name isEqualToString:@"."] ||
        [name isEqualToString:@".."] || [self.array containsObject:name]) {
        sender.text = isFooterView ? @"" : previous;
        showDialog(localize(@"Error", nil), @"Choose a unique instance name without slashes.");
        return;
    }
    NSError *error = nil;
    NSString *dest = [NSString stringWithFormat:@"%s/instances/%@", getenv("POJAV_HOME"), name];
    NSFileManager *fm = NSFileManager.defaultManager;
    BOOL success;
    if (isFooterView) {
        success = [fm createDirectoryAtPath:dest withIntermediateDirectories:NO attributes:nil error:&error];
    } else {
        // Move the link away from the selected directory before renaming it.
        if ([getPrefObject(@"general.game_directory") isEqualToString:previous] &&
            ![self changeSelectionTo:@"default"]) {
            sender.text = previous;
            return;
        }
        NSString *source = [NSString stringWithFormat:@"%s/instances/%@", getenv("POJAV_HOME"), previous];
        success = [fm moveItemAtPath:source toPath:dest error:&error];
    }
    if (success) {
        if (isFooterView) {
            [self.array addObject:name];
            sender.text = @"";
        } else {
            self.array[row] = name;
            sender.placeholder = name;
            sender.text = name;
        }
        [self changeSelectionTo:name];
    } else {
        sender.text = isFooterView ? @"" : previous;
        showDialog(localize(@"Error", nil), error.localizedDescription);
    }
    [self.tableView reloadData];
}

- (BOOL)textField:(UITextField *)textField shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)string {
    [textField invalidateIntrinsicContentSize];
    CGRect frame = textField.frame;
    frame.size.width = MAX(50, textField.intrinsicContentSize.width + 10);
    textField.frame = frame;
    return YES;
}

/// 重新应用背景效果：当 BackgroundUIEffectChanged 通知到达时调用，
/// 通过 BackgroundManager 重新设置当前视图控制器的透明度/毛玻璃效果，
/// 确保 tableView 背景透明、全局背景能够正常透出。
- (void)reapplyBackgroundEffect {
    [[BackgroundManager sharedManager] makeViewControllerTransparent:self];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
