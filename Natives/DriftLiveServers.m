#import "DriftLiveServers.h"
#import "DriftServerNBT.h"
#import "PLProfiles.h"
#import "LauncherPreferences.h"
#include <zlib.h>
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary*,NSString*);
static NSString *ServerRoot(void){const char*p=getenv("POJAV_GAME_DIR");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
static BOOL Inside(NSString*p,NSString*root){return p.length&&root.length&&([p isEqual:root]||[p hasPrefix:[root stringByAppendingString:@"/"]]);}
static NSDictionary *Field(NSString*k,NSString*t,NSString*kind,NSString*v){return @{@"key":k,@"title":t,@"kind":kind,@"value":v?:@""};}
static NSData*Gzip(NSData*d,BOOL decompress){
    if(d.length>16*1024*1024||!d.length)return nil;z_stream s={0};int status=decompress?inflateInit2(&s,15+16):deflateInit2(&s,Z_DEFAULT_COMPRESSION,Z_DEFLATED,15+16,8,Z_DEFAULT_STRATEGY);if(status!=Z_OK)return nil;
    s.next_in=(Bytef*)d.bytes;s.avail_in=(uInt)d.length;NSMutableData*out=[NSMutableData data];unsigned char b[32768];
    do{s.next_out=b;s.avail_out=sizeof b;status=decompress?inflate(&s,Z_NO_FLUSH):deflate(&s,Z_FINISH);NSUInteger n=sizeof b-s.avail_out;if(out.length+n>16*1024*1024){status=Z_MEM_ERROR;break;}[out appendBytes:b length:n];}while(status==Z_OK);
    BOOL valid=status==Z_STREAM_END&&s.avail_in==0;if(decompress)inflateEnd(&s);else deflateEnd(&s);return valid?out:nil;
}
static NSData *NBTText(NSString*s){
    NSMutableData*out=[NSMutableData dataWithLength:2];for(NSUInteger i=0;i<s.length;i++){unsigned x=[s characterAtIndex:i];unsigned char b[3];NSUInteger n;if(x>0&&x<0x80){b[0]=x;n=1;}else if(x<0x800){b[0]=0xc0|(x>>6);b[1]=0x80|(x&63);n=2;}else{b[0]=0xe0|(x>>12);b[1]=0x80|((x>>6)&63);b[2]=0x80|(x&63);n=3;}[out appendBytes:b length:n];if(out.length-2>65535)return nil;}NSUInteger n=out.length-2;unsigned char h[2]={n>>8,n&255};[out replaceBytesInRange:NSMakeRange(0,2) withBytes:h];return out;
}
static NSString *NBTString(NSData*d,size_t offset,size_t length){
    if(length<2||offset>d.length||length>d.length-offset)return nil;const unsigned char*b=(const unsigned char*)d.bytes+offset+2;NSUInteger n=length-2;
    NSMutableData*chars=[NSMutableData data];for(NSUInteger i=0;i<n;){unsigned c=b[i++];unichar x;if(c>0&&c<0x80)x=c;else if((c&0xe0)==0xc0&&i<n&&(b[i]&0xc0)==0x80){x=((c&31)<<6)|(b[i++]&63);if(x<128&&x!=0)return nil;}else if((c&0xf0)==0xe0&&i+1<n&&(b[i]&0xc0)==0x80&&(b[i+1]&0xc0)==0x80){x=((c&15)<<12)|((b[i]&63)<<6)|(b[i+1]&63);i+=2;if(x<0x800)return nil;}else return nil;[chars appendBytes:&x length:sizeof x];}
    return [[NSString alloc]initWithCharacters:chars.bytes length:chars.length/sizeof(unichar)];
}
static void AddTag(NSMutableData*d,NSString*key,NSString*value){unsigned char type=8;[d appendBytes:&type length:1];[d appendData:NBTText(key)];[d appendData:NBTText(value)];}
static NSData*EmptyServers(void){const unsigned char b[]={10,0,0,9,0,7,'s','e','r','v','e','r','s',10,0,0,0,0,0};return [NSData dataWithBytes:b length:sizeof b];}
static NSString*Address(NSString*host,NSString*port){
    host=[host stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];NSScanner*s=[NSScanner scannerWithString:port];NSInteger n;if(!host.length||host.length>253||[host rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@" /\\@?#\r\n\t"]].location!=NSNotFound||![s scanInteger:&n]||!s.isAtEnd||n<1||n>65535)return nil;
    BOOL bracket=[host hasPrefix:@"["]&&[host hasSuffix:@"]"];if([host containsString:@":"]&&!bracket)host=[NSString stringWithFormat:@"[%@]",host];return n==25565?host:[NSString stringWithFormat:@"%@:%ld",host,(long)n];
}
static NSArray*SplitAddress(NSString*address){NSString*host=address?:@"",*port=@"25565";NSRange last=[host rangeOfString:@":" options:NSBackwardsSearch];if(last.location!=NSNotFound&&(([host hasPrefix:@"["]&&[[host substringToIndex:last.location] hasSuffix:@"]"])||[[host componentsSeparatedByString:@":"] count]==2)){NSString*candidate=[host substringFromIndex:last.location+1];if(candidate.integerValue>0&&candidate.integerValue<=65535){port=candidate;host=[host substringToIndex:last.location];}}return @[host,port];}
@interface DriftLiveServers ()
@property(nonatomic,copy) NSString*identifier,*store,*root,*dir,*path,*query,*loadError;
@property(nonatomic,copy) NSDictionary*profile;
@property(nonatomic,strong) NSData*disk,*nbt;
@property(nonatomic) BOOL compressed,dark,exists;
@property(nonatomic) DriftServerList list;
@property(nonatomic,weak) DriftProfileConfigViewController*page,*detail;
@property(nonatomic,strong) NSMutableDictionary*form;
@property(nonatomic) NSInteger editing;
@end
@implementation DriftLiveServers
- (BOOL)current{return [ServerRoot() isEqual:self.root]&&[PLProfiles.current.profilePath isEqual:self.store]&&[PLProfiles.current.profiles[self.identifier] isEqual:self.profile]&&[amePCLVersionGameDirAbsolute(self.profile,nil).stringByResolvingSymlinksInPath isEqual:self.dir]&&[self.path.stringByResolvingSymlinksInPath isEqual:self.path];}
- (BOOL)allowed{return [self current]&&(!self.canEdit||self.canEdit());}
- (DriftProfileConfigViewController*)pageForProfile:(NSString*)identifier dark:(BOOL)dark{
    NSDictionary*p=PLProfiles.current.profiles[identifier?:@""];NSString*root=ServerRoot(),*dir=amePCLVersionGameDirAbsolute(p,nil).stringByResolvingSymlinksInPath;if(![p isKindOfClass:NSDictionary.class]||!Inside(dir,root)||![[NSFileManager.defaultManager attributesOfItemAtPath:dir error:nil][NSFileType] isEqual:NSFileTypeDirectory])return nil;
    self.identifier=identifier;self.profile=p.copy;self.store=PLProfiles.current.profilePath;self.root=root;self.dir=dir;self.path=[dir stringByAppendingPathComponent:@"servers.dat"];self.dark=dark;self.query=@"";
    DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:@"Servers" dark:dark];self.page=page;__weak typeof(self)w=self;
    page.didReturn=^{if(self.didReturn)self.didReturn();};page.didOpenRoute=^(NSString*r){if([r isEqual:@"refresh"]){[w load];[w render];}else if([r isEqual:@"add"])[w edit:-1];else if([r hasPrefix:@"server:"])[w edit:[[r substringFromIndex:7] integerValue]];};
    page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(![k isEqual:@"search"]){reply(@"Unsupported field.");return;}w.query=v;[w render];reply(nil);};
    [self load];[self render];return page;
}
- (void)load{
    self.loadError=nil;self.nbt=nil;self.disk=nil;self.exists=NO;
    if(![self current]){self.loadError=@"Instance changed or server file path is unsafe.";return;}
    NSDictionary*a=[NSFileManager.defaultManager attributesOfItemAtPath:self.path error:nil];
    if(a){self.exists=YES;if(![a[NSFileType] isEqual:NSFileTypeRegular]||[a[NSFileSize] unsignedLongLongValue]>16*1024*1024){self.loadError=@"Unsupported server file.";return;}self.disk=[NSData dataWithContentsOfFile:self.path];if(!self.disk){self.loadError=@"Cannot read servers.dat.";return;}}
    const unsigned char*b=self.disk.bytes;self.compressed=self.disk.length>=2&&b[0]==0x1f&&b[1]==0x8b;
    NSData*d=self.exists?(self.compressed?Gzip(self.disk,YES):self.disk):EmptyServers();DriftServerList l={0};if(!d||!DriftServerNBTList(d.bytes,d.length,&l)){self.loadError=@"Cannot safely read this server list. Existing data is unchanged.";return;}
    // Validate every exact compound before allowing any edit.
    size_t pos=l.entriesStart;for(uint32_t i=0;i<l.count;i++){DriftServerEntry e;if(!DriftServerNBTEntryAtOffset(d.bytes,d.length,&l,pos,&e)||!NBTString(d,e.nameOffset,e.nameLength)||!NBTString(d,e.ipOffset,e.ipLength)){self.loadError=@"Unsupported server entry. Existing data is unchanged.";return;}pos=e.end;}
    self.nbt=d;self.list=l;
}
- (void)render{
    NSMutableArray*f=[NSMutableArray arrayWithObjects:Field(@"search",@"Find a server",@"text",self.query),Field(@"refresh",@"Refresh saved servers",@"route",@"Refresh"),nil];if(self.loadError){[f addObject:Field(@"error",self.loadError,@"read",@"")];}
    else{[f addObject:Field(@"add",@"Add server",@"route",@"Add")];size_t pos=self.list.entriesStart;for(uint32_t i=0;i<self.list.count;i++){DriftServerList l=self.list;DriftServerEntry e;if(!DriftServerNBTEntryAtOffset(self.nbt.bytes,self.nbt.length,&l,pos,&e))break;pos=e.end;NSString*n=NBTString(self.nbt,e.nameOffset,e.nameLength),*ip=NBTString(self.nbt,e.ipOffset,e.ipLength);if(self.query.length&&![n localizedCaseInsensitiveContainsString:self.query]&&![ip localizedCaseInsensitiveContainsString:self.query])continue;[f addObject:Field([NSString stringWithFormat:@"server:%u",i],n,@"route",ip)];}}
    [self.page applyName:[NSString stringWithFormat:@"%@ · actual Minecraft saved servers",self.profile[@"name"]?:self.identifier] fields:f];
}
- (void)message:(NSString*)text{UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Servers" message:text preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[(self.detail?:self.page) presentViewController:a animated:YES completion:nil];}
- (NSArray*)detailFields{
    NSMutableArray*f=[NSMutableArray arrayWithArray:@[Field(@"name",@"Display name",@"text",self.form[@"name"]),Field(@"host",@"Address",@"text",self.form[@"host"]),Field(@"port",@"Port",@"number",self.form[@"port"]),Field(@"save",@"Save server",@"route",@"Save")]];if(self.editing>=0){[f addObject:Field(@"autojoin",@"Use for automatic join",@"route",@"Use")];[f addObject:Field(@"remove",@"Remove server",@"route",@"Remove")];}return f;
}
- (void)edit:(NSInteger)index{
    if(!self.nbt||![self allowed]||(index>=0&&(uint32_t)index>=self.list.count))return;NSString*n=@"New server",*ip=@"";if(index>=0){DriftServerList l=self.list;DriftServerEntry e;if(!DriftServerNBTEntryAt(self.nbt.bytes,self.nbt.length,&l,(uint32_t)index,&e))return;n=NBTString(self.nbt,e.nameOffset,e.nameLength);ip=NBTString(self.nbt,e.ipOffset,e.ipLength);}NSArray*parts=SplitAddress(ip);self.editing=index;self.form=[@{@"name":n?:@"",@"host":parts[0],@"port":parts[1]} mutableCopy];
    DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:index<0?@"Add server":@"Server details" dark:self.dark];self.detail=page;[page applyName:self.profile[@"name"]?:self.identifier fields:[self detailFields]];__weak typeof(self)w=self;
    page.didReturn=^{w.detail=nil;if(w.didReturnDetail)w.didReturnDetail();};page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(!w.form[k]){reply(@"Invalid field.");return;}w.form[k]=v;[w.detail applyName:w.profile[@"name"]?:w.identifier fields:[w detailFields]];reply(nil);};
    page.didOpenRoute=^(NSString*r){if([r isEqual:@"save"])[w commit:NO];else if([r isEqual:@"remove"])[w confirmRemove];else if([r isEqual:@"autojoin"])[w autojoin];};if(self.didOpenDetail)self.didOpenDetail(page);
}
- (BOOL)diskMatches{
    NSData*d=[NSData dataWithContentsOfFile:self.path];if(self.exists)return d&&[d isEqual:self.disk]&&[[NSFileManager.defaultManager attributesOfItemAtPath:self.path error:nil][NSFileType] isEqual:NSFileTypeRegular];return ![NSFileManager.defaultManager fileExistsAtPath:self.path];
}
- (void)commit:(BOOL)remove{
    if(![self allowed]||![self diskMatches]){[self message:@"The instance or server file changed. Refresh before editing."];return;}
    NSString*name=[self.form[@"name"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet],*ip=Address(self.form[@"host"],self.form[@"port"]);if(!remove&&(!name.length||name.length>100||!ip)){[self message:@"Enter a server name, valid host, and port 1–65535."];return;}
    NSMutableData*next=[self.nbt mutableCopy];DriftServerList l=self.list;uint32_t count=l.count;
    if(self.editing<0&&!remove){if(count>=10000){[self message:@"Server list is full."];return;}NSMutableData*entry=[NSMutableData data];AddTag(entry,@"name",name);AddTag(entry,@"ip",ip);unsigned char stop=0;[entry appendBytes:&stop length:1];[next replaceBytesInRange:NSMakeRange(l.entriesEnd,0) withBytes:entry.bytes length:entry.length];count++;unsigned char compound=10;[next replaceBytesInRange:NSMakeRange(l.countOffset-1,1) withBytes:&compound];}
    else{DriftServerEntry e;if(self.editing<0||!DriftServerNBTEntryAt(next.bytes,next.length,&l,(uint32_t)self.editing,&e))return;if(remove){[next replaceBytesInRange:NSMakeRange(e.start,e.end-e.start) withBytes:NULL length:0];count--;}else{NSData*n=NBTText(name),*i=NBTText(ip);if(!n||!i)return;NSRange nr=NSMakeRange(e.nameOffset,e.nameLength),ir=NSMakeRange(e.ipOffset,e.ipLength);if(nr.location>ir.location){[next replaceBytesInRange:nr withBytes:n.bytes length:n.length];[next replaceBytesInRange:ir withBytes:i.bytes length:i.length];}else{[next replaceBytesInRange:ir withBytes:i.bytes length:i.length];[next replaceBytesInRange:nr withBytes:n.bytes length:n.length];}}}
    unsigned char b[4]={count>>24,count>>16,count>>8,count};[next replaceBytesInRange:NSMakeRange(l.countOffset,4) withBytes:b];DriftServerList verified;if(!DriftServerNBTList(next.bytes,next.length,&verified)||verified.count!=count){[self message:@"Could not validate the modified server list."];return;}
    NSData*d=self.compressed?Gzip(next,NO):next;NSError*error=nil;
    if(![self allowed]||![self diskMatches]){[self message:@"Server list changed while preparing your edit."];return;}
    if(!d||![d writeToFile:self.path options:NSDataWritingAtomic error:&error]){[self message:error.localizedDescription?:@"Unable to save server list."];return;}
    [self load];[self render];self.detail=nil;if(self.didReturnDetail)self.didReturnDetail();if(self.didChange)self.didChange();
}
- (void)confirmRemove{UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Remove this server?" message:@"Only this saved server entry is removed. Worlds and other entries are unchanged." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){[w commit:YES];}]];[self.detail presentViewController:a animated:YES completion:nil];}
- (void)autojoin{
    NSString*ip=Address(self.form[@"host"],self.form[@"port"]);if(!ip||![self allowed]){[self message:@"Invalid server address or instance changed."];return;}NSMutableDictionary*p=[self.profile mutableCopy];p[@"serverIp"]=ip;NSError*e=nil;if(![PLProfiles.current replaceProfileNamed:self.identifier expected:self.profile replacement:p newName:self.identifier error:&e]){[self message:e.localizedDescription?:@"Cannot save autojoin preference."];return;}self.profile=p.copy;if(self.didChange)self.didChange();[self message:@"Saved for the next launch. No connection was started."];
}
@end
