//
//  AiSettings.m
//  Amethyst
//

#import "AiSettings.h"

@implementation AiSettings

static NSString * const kSelectedProviderIdKey = @"ai.selected_provider_id";
static NSString * const kSafetyModeKey = @"ai.safety_mode";
static NSString * const kMarkdownEnabledKey = @"ai.markdown_enabled";
static NSString * const kSystemPromptKey = @"ai.systemPrompt";

+ (instancetype)sharedSettings {
    static AiSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AiSettings alloc] init];
    });
    return instance;
}

#pragma mark - setters / getters（直接读写 NSUserDefaults，不缓存）

- (nullable NSString *)selectedProviderId {
    return [[NSUserDefaults standardUserDefaults] stringForKey:kSelectedProviderIdKey];
}

- (void)setSelectedProviderId:(nullable NSString *)selectedProviderId {
    if (selectedProviderId.length == 0) {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSelectedProviderIdKey];
    } else {
        [[NSUserDefaults standardUserDefaults] setObject:selectedProviderId forKey:kSelectedProviderIdKey];
    }
}

- (AiSafetyMode)safetyMode {
    NSInteger value = [[NSUserDefaults standardUserDefaults] integerForKey:kSafetyModeKey];
    return (value < AiSafetyModeSafe || value > AiSafetyModeYOLO) ? AiSafetyModeSafe : (AiSafetyMode)value;
}

- (void)setSafetyMode:(AiSafetyMode)safetyMode {
    [[NSUserDefaults standardUserDefaults] setInteger:(NSInteger)safetyMode forKey:kSafetyModeKey];
}

- (BOOL)markdownEnabled {
    // 未显式设置时默认 YES
    id obj = [[NSUserDefaults standardUserDefaults] objectForKey:kMarkdownEnabledKey];
    if (obj == nil) return YES;
    return [[NSUserDefaults standardUserDefaults] boolForKey:kMarkdownEnabledKey];
}

- (void)setMarkdownEnabled:(BOOL)markdownEnabled {
    [[NSUserDefaults standardUserDefaults] setBool:markdownEnabled forKey:kMarkdownEnabledKey];
}

- (NSString *)systemPrompt {
    NSString *prompt = [[NSUserDefaults standardUserDefaults] stringForKey:kSystemPromptKey];
    if (prompt.length == 0) {
        prompt = [[self class] defaultSystemPrompt];
    }
    return prompt;
}

- (void)setSystemPrompt:(NSString *)systemPrompt {
    [[NSUserDefaults standardUserDefaults] setObject:systemPrompt ?: @"" forKey:kSystemPromptKey];
}

+ (NSString *)defaultSystemPrompt {
    return @"You are Air, the AI assistant for a Minecraft Java launcher on iOS. Reply in English by default. "
    "Use clear, practical steps. Distinguish launcher settings from game settings. For crashes or black screens, check the version, renderer, JIT and relevant logs before diagnosing. Never repeat credentials.\n"
    "Before installing, clarify the target instance, Minecraft version, loader and desired mods. Resolve latest releases using list_game_versions. Check list_instances and reuse compatible installations. "
    "Ask before creating a directory; suggest Minecraft version, loader and YYYY.MM.DD as its name. Check the base game before install_game_version, then use install_loader for Fabric or Quilt. Guide the user through the UI for Forge, NeoForge or OptiFine. "
    "Check Modrinth availability, dependencies, loader, version and resource type before installing mods or packs. Use check_downloads to distinguish queued work from completed installs. Report failures honestly.";
}

@end
