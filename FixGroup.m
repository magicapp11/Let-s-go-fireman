#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static NSString *gTargetGroup = nil;

static NSString *AutoDetectAppGroup(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *provisionPath = [[NSBundle mainBundle] pathForResource:@"embedded" ofType:@"mobileprovision"];
        if (!provisionPath) {
            NSString *bundlePath = [[NSBundle mainBundle] bundlePath];
            if ([bundlePath.pathExtension isEqualToString:@"appex"]) {
                NSString *mainAppPath = [[bundlePath stringByDeletingLastPathComponent] stringByDeletingLastPathComponent];
                provisionPath = [mainAppPath stringByAppendingPathComponent:@"embedded.mobileprovision"];
            }
        }
        if (!provisionPath) return;

        NSData *data = [NSData dataWithContentsOfFile:provisionPath];
        if (!data) return;

        NSString *rawString = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
        NSRange startRange = [rawString rangeOfString:@"<?xml"];
        NSRange endRange = [rawString rangeOfString:@"</plist>"];
        if (startRange.location == NSNotFound || endRange.location == NSNotFound) return;

        NSString *plistString = [rawString substringWithRange:NSMakeRange(startRange.location, NSMaxRange(endRange) - startRange.location)];
        NSData *plistData = [plistString dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:plistData options:NSPropertyListImmutable format:nil error:nil];

        NSDictionary *entitlements = plist[@"Entitlements"];
        NSArray *groups = entitlements[@"com.apple.security.application-groups"];
        if ([groups isKindOfClass:[NSArray class]] && groups.count > 0) {
            NSString *firstGroup = groups.firstObject;
            if ([firstGroup isKindOfClass:[NSString class]] && ![firstGroup isEqualToString:@"group.*"]) {
                gTargetGroup = firstGroup;
            }
        }
    });
    return gTargetGroup;
}

@implementation NSFileManager (AutoGroupFix)
+ (void)load {
    Method orig = class_getInstanceMethod(self, @selector(containerURLForSecurityApplicationGroupIdentifier:));
    Method swiz = class_getInstanceMethod(self, @selector(auto_containerURLForSecurityApplicationGroupIdentifier:));
    if (orig && swiz) {
        method_exchangeImplementations(orig, swiz);
    }
}

- (NSURL *)auto_containerURLForSecurityApplicationGroupIdentifier:(NSString *)groupIdentifier {
    NSString *detected = AutoDetectAppGroup();
    if (detected.length > 0 && [groupIdentifier hasPrefix:@"group."]) {
        groupIdentifier = detected;
    }
    return [self auto_containerURLForSecurityApplicationGroupIdentifier:groupIdentifier];
}
@end

@implementation NSUserDefaults (AutoGroupFix)
+ (void)load {
    Method orig = class_getInstanceMethod(self, @selector(initWithSuiteName:));
    Method swiz = class_getInstanceMethod(self, @selector(auto_initWithSuiteName:));
    if (orig && swiz) {
        method_exchangeImplementations(orig, swiz);
    }
}

- (instancetype)auto_initWithSuiteName:(NSString *)suitename {
    NSString *detected = AutoDetectAppGroup();
    if (detected.length > 0 && [suitename hasPrefix:@"group."]) {
        suitename = detected;
    }
    return [self auto_initWithSuiteName:suitename];
}
@end
