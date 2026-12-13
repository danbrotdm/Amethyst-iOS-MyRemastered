#import <Foundation/Foundation.h>

// Only JSON search/list requests use this session. Large asset downloads and
// existing detail requests retain their own session policies.
static inline NSURLSession *PLCatalogSession(void) {
    static NSURLSession *session;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.timeoutIntervalForRequest = 10.0;
        config.timeoutIntervalForResource = 15.0;
        config.HTTPMaximumConnectionsPerHost = 4;
        config.waitsForConnectivity = NO;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    return session;
}
