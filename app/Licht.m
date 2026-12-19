#import <Cocoa/Cocoa.h>
#import <IOKit/hid/IOHIDManager.h>
#include <unistd.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <errno.h>
#define FABRIKLICHT_UDP_PORT 43821
static IOHIDDeviceRef dev;
static int connectUSB(void){
 io_iterator_t it;
 IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("IOHIDDevice"),&it);
 io_service_t s;
 while((s=IOIteratorNext(it))){
 IOHIDDeviceRef d=IOHIDDeviceCreate(NULL,s); IOObjectRelease(s);
 if(!d)continue;
 #define prop(x) [(__bridge NSNumber*)IOHIDDeviceGetProperty(d,CFSTR(x)) intValue]
 if(prop("VendorID")==0x46d && prop("ProductID")==0xc33c && prop("MaxOutputReportSize")==64){
 int r=IOHIDDeviceOpen(d,0);fprintf(stderr,"G513 open %08x\n",r);
 if(!r){dev=d;break;}}
 CFRelease(d);}
 IOObjectRelease(it);return dev!=NULL;
}
static void releaseUSB(void){if(dev){IOHIDDeviceClose(dev,0);CFRelease(dev);dev=NULL;}}
static int sendLED(unsigned char *b,int n){
 int r=IOHIDDeviceSetReport(dev,kIOHIDReportTypeOutput,b[0],b,n);
 if(r)fprintf(stderr,"report %x: %08x\n",b[0],r);
 usleep(1500);return !r;
}
static int frame(int t,int m,double hp,double shield,double progress,int damage){
 if(!dev&&!connectUSB())return 0;
 int keys[112],count=0;
 for(int k=4;k<=101;k++)keys[count++]=k;
 for(int k=224;k<=231;k++)keys[count++]=k;
 int pos=0;
 while(pos<count){
 unsigned char b[64]={18,255,12,58,0,1,0,14};
 for(int j=8;j<64&&pos<count;j+=4){
 int k=keys[pos++],c=damage?0xff0000:0xff5700;
 if(k==23&&t)c=0x00ff28;
 if(k==16&&m)c=0xff0000;
 if(k>=58&&k<=69){
 if(shield>0||hp>=0){
 double fill=fmin(1.,fmax(0.,(shield>0?shield:hp)*12.-(k-58)));
 c=shield>0?((int)lround(157*fill)<<8)|(int)lround(255*fill):
 ((int)lround(255*fill)<<16)|((int)lround(22*fill)<<8)|(int)lround(22*fill);
 }
 }
 if(progress>=0){
 const char *rows[]={"\x29\x3a\x3b\x3c\x3d\x3e\x3f\x40\x41\x42\x43\x44\x45\x46\x47\x48","\x35\x1e\x1f\x20\x21\x22\x23\x24\x25\x26\x27\x2d\x2e\x2a\x49\x4a\x4b\x53\x54\x55\x56","\x2b\x14\x1a\x08\x15\x17\x1c\x18\x0c\x12\x13\x2f\x30\x31\x4c\x4d\x4e\x5f\x60\x61\x57","\x39\x04\x16\x07\x09\x0a\x0b\x0d\x0e\x0f\x33\x34\x32\x28   \x5c\x5d\x5e","\xe1\x64\x1d\x1b\x06\x19\x05\x11\x10\x36\x37\x38\xe5  \x52 \x59\x5a\x5b\x58","\xe0\xe3\xe2   \x2c   \xe6\xe7\x65\xe4\x50\x51\x4f\x62 \x63"};
 int col=12;for(int a=0;a<6;a++){const char *p=strchr(rows[a],k);if(p){col=p-rows[a];break;}}
 // Fraction of this column covered by the loading bar.
 double coverage=fmin(1.0,fmax(0.0,progress*21.0-col));
 c=((int)lround(255*coverage)<<16)|((int)lround(87*coverage)<<8);}
 b[j]=k;b[j+1]=c>>16;b[j+2]=c>>8;b[j+3]=c;}
 if(!sendLED(b,64)){releaseUSB();return 0;}}
 unsigned char commit[20]={17,255,12,90};
 if(!sendLED(commit,20)){releaseUSB();return 0;}return 1;
}
#import <IOKit/hid/IOHIDLib.h>
static NSString *root;
static NSStatusItem *item;
static NSMenuItem *status;
static double demo,flashT,red,last, retry,health=-1,shield=-1;
static BOOL paused,active,loading;
static int gameAlert;
static double stateReceivedAt;
static int udpFD=-1;
static dispatch_source_t udpSource;
static BOOL udpListening;
static NSMutableSet<NSString*> *researchKeys;
static NSString *path(NSString *s){return [root stringByAppendingPathComponent:s];}
static NSString *readText(NSString *s){return [NSString stringWithContentsOfFile:path(s) encoding:NSUTF8StringEncoding error:nil]?:@"";}
static void handleUDP(NSString *message){
 const char *line=message.UTF8String;
 if(!line)return;
 int player=0,alarm=0;long long tick=0;double h=-1,s=-1;
 if(sscanf(line,"FBL1|S|%d|%lld|%lf|%lf|%d",&player,&tick,&h,&s,&alarm)==6){
  double now=NSDate.timeIntervalSinceReferenceDate;
  if((h>=0&&health>=0&&h<health)||(s>=0&&shield>=0&&s<shield))red=now+.25;
  health=h;shield=s;gameAlert=alarm;stateReceivedAt=now;return;
 }
 char name[192]={0};
 if(sscanf(line,"FBL1|R|%d|%lld|%191[^|]",&player,&tick,name)==3){
  NSString *key=[NSString stringWithFormat:@"%d|%lld|%s",player,tick,name];
  if(!researchKeys)researchKeys=[NSMutableSet new];
  if(![researchKeys containsObject:key]){
   [researchKeys addObject:key];flashT=NSDate.timeIntervalSinceReferenceDate+8;
  }
 }
}
static BOOL startUDP(void){
 int fd=socket(AF_INET,SOCK_DGRAM,IPPROTO_UDP);
 if(fd<0)return NO;
 int flags=fcntl(fd,F_GETFL,0);
 if(flags>=0)fcntl(fd,F_SETFL,flags|O_NONBLOCK);
 struct sockaddr_in address={0};
 address.sin_len=sizeof(address);address.sin_family=AF_INET;
 address.sin_port=htons(FABRIKLICHT_UDP_PORT);
 address.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
 if(bind(fd,(struct sockaddr*)&address,sizeof(address))<0){close(fd);return NO;}
 udpFD=fd;
 udpSource=dispatch_source_create(DISPATCH_SOURCE_TYPE_READ,(uintptr_t)fd,0,dispatch_get_global_queue(QOS_CLASS_UTILITY,0));
 if(!udpSource){close(fd);udpFD=-1;return NO;}
 dispatch_source_set_event_handler(udpSource,^{
  char data[1024];ssize_t size;
  while((size=recvfrom(fd,data,sizeof(data)-1,0,NULL,NULL))>0){
   data[size]=0;
   NSString *message=[[NSString alloc]initWithBytes:data length:(NSUInteger)size encoding:NSUTF8StringEncoding];
   if(message)dispatch_async(dispatch_get_main_queue(),^{handleUDP(message);});
  }
 });
 dispatch_source_set_cancel_handler(udpSource,^{close(fd);});
 dispatch_resume(udpSource);return YES;
}
static void stopUDP(void){if(udpSource){dispatch_source_cancel(udpSource);udpSource=nil;udpFD=-1;}}
#import <ScreenCaptureKit/ScreenCaptureKit.h>
static BOOL busy;
static double measured=-1,seen;
static int generation;
static SCContentFilter *filter;
static void captureBar(void){
 if(busy||!CGPreflightScreenCaptureAccess())return;
 busy=YES;int gen=generation;
 if(!filter){
 [SCShareableContent getShareableContentExcludingDesktopWindows:YES onScreenWindowsOnly:YES completionHandler:^(SCShareableContent *content,NSError *error){
 dispatch_async(dispatch_get_main_queue(),^{
 if(gen==generation)for(SCWindow *w in content.windows){
 if([w.owningApplication.bundleIdentifier isEqual:@"com.factorio"]&&w.frame.size.width>600){filter=[[SCContentFilter alloc]initWithDesktopIndependentWindow:w];break;}}
 busy=NO;});}];return;}
 SCStreamConfiguration *cfg=[SCStreamConfiguration new];cfg.width=640;cfg.height=360;cfg.showsCursor=NO;cfg.ignoreShadowsSingleWindow=YES;
 [SCScreenshotManager captureImageWithFilter:filter configuration:cfg completionHandler:^(CGImageRef img,NSError *err){
 double result=-1;
 if(img){
 unsigned char *buf=calloc(640*360,4);
 CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
 CGContextRef ctx=CGBitmapContextCreate(buf,640,360,8,2560,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
 CGContextDrawImage(ctx,CGRectMake(0,0,640,360),img);
 int best=0;
 for(int y=195;y<290;y++){
 unsigned char *p=buf+y*2560;
 for(int x=70;x<300;x++){
 int a=x;
 while(x<630&&p[4*x]>200&&p[4*x+1]>95&&p[4*x+1]<210&&p[4*x+2]<95)x++;
 int n=x-a;
 if(n>best&&n>=7&&n<=645-2*a&&p[4*(a-4)]<85){best=n;result=fmin(1.,(double)n/(640-2*a));}
 }}
 CGContextRelease(ctx);CGColorSpaceRelease(cs);free(buf);}
 dispatch_async(dispatch_get_main_queue(),^{busy=NO;if(gen==generation){if(err)filter=nil;if(result>measured){measured=result;seen=NSDate.timeIntervalSinceReferenceDate;}}});
 }];
}

static void tick(void){
 double now=NSDate.timeIntervalSinceReferenceDate;
 static double poll;
 if(!loading&&demo<=now&&now-poll<.045)return;
 poll=now;loading=NO;
 BOOL test=demo>now;
 BOOL game=[NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier isEqual:@"com.factorio"];
 if(paused||(!game&&!test)){
 if(active){releaseUSB();active=NO;last=0;}
 status.title=paused?@"Pausiert – USB freigegeben":@"Warte auf Factorio im Vordergrund";
 item.button.title=paused?@"FL Ⅱ":@"FL";return;}
 if(now<retry)return;
 int alarm=0; double progress=-1,h=-1,s=-1;
 if(test){double elapsed=6-(demo-now);if(elapsed<2)progress=elapsed/2;else{h=.58;s=elapsed<4?.34:0;}}
 else{
 if(stateReceivedAt>0&&now-stateReceivedAt<3){h=health;s=shield;alarm=gameAlert;}
 else{
 static BOOL done; static NSDate *created; static double start,atlas,highest,displayed,previousTime;
 NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:path(@"factorio-current.log") error:nil];
 NSDate *stamp=attrs.fileCreationDate;
 if(stamp&&![stamp isEqual:created]){
 created=stamp;done=NO;start=now;atlas=0;highest=displayed=0;previousTime=now;generation++;filter=nil;measured=-1;}
 NSString *log=done?@"":readText(@"factorio-current.log");
 if([log containsString:@"Factorio initialised"]){done=YES;filter=nil;generation++;}
 if(log.length&&!done){
 captureBar();
 if(!atlas&&[log containsString:@"Created an atlas"])atlas=now;
 double estimate=atlas?.18+.79*fmin(1.,(now-atlas)/18.):fmin(.17,.03+.04*(now-start));
 if([log containsString:@"Sprites loaded"])estimate=.99;
 if(measured>=0)estimate=fmin(.99,measured+fmax(0.,now-seen-1.5)*.043);
 highest=fmax(highest,estimate);
 // Smooth small jumps between sampled frames, with at most half a column of lag.
 double dt=fmax(0.,now-previousTime);
 previousTime=now;
 displayed=fmax(highest-.5/21.,displayed+(highest-displayed)*(-expm1(-dt/.085)));
 progress=displayed;
 }
 }
 }
 loading=progress>=0;
 int blink=((int64_t)(now*4))%2;
 int t=(test||flashT>now)&&blink,m=(test||alarm)&&blink;
 if(s<0&&h>=1)h=-1;
 NSString *sig=[NSString stringWithFormat:@"%d%d %.5f %.5f %.5f %d",t,m,h,s,progress,red>now];
 static NSString *prev;
 if(active&&[prev isEqual:sig]&&now-last<(progress>=0?.35:2))return;
 active=YES;prev=sig;last=now;
 if(!frame(t,m,h,s,progress,red>now)){
 status.title=@"USB blockiert – Eingabeüberwachung prüfen";
 item.button.title=@"FL !";retry=now+4;last=0;return;}
 item.button.title=@"FL ●";status.title=test?@"USB-Test gesendet":(!udpListening?@"UDP-Port 43821 nicht verfügbar":(!stateReceivedAt||now-stateReceivedAt>=3)?@"Keine Spieldaten – Startoption --enable-lua-udp 0 prüfen":progress>=0?(measured>=0?@"Ladebalken erkannt":@"Ladefortschritt geschätzt"):@"G513 – USB-Ausgabe erfolgreich");
}
@interface Controller:NSObject
@end
@implementation Controller
-(void)test:(id)sender{paused=NO;retry=0;demo=NSDate.timeIntervalSinceReferenceDate+6;tick();}
-(void)pause:(NSMenuItem*)sender{paused=!paused;sender.title=paused?@"Fortsetzen":@"Pausieren";tick();}
-(void)allow:(id)sender{CGRequestListenEventAccess();[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]];}
-(void)screen:(id)sender{CGRequestScreenCaptureAccess();}
-(void)quit:(id)sender{releaseUSB();stopUDP();[NSApp terminate:nil];}
@end
int main(int argc,char **argv){@autoreleasepool{
 root=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/factorio"];
 if(argc>1&&!strcmp(argv[1],"--test")){for(int i=0;i<6;i++){if(!frame(i%2,0,-1,-1,-1,0))return 1;usleep(300000);}releaseUSB();return 0;}
 [NSApplication sharedApplication];
 udpListening=startUDP();
 static Controller *ctl;ctl=[Controller new];
 item=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
 NSMenu *menu=[NSMenu new];status=[menu addItemWithTitle:@"Fabriklicht" action:nil keyEquivalent:@""];
 for(NSArray *pair in @[@[@"G513 testen (6 s)",@"test:"],@[@"Pausieren",@"pause:"],@[@"USB-Zugriff erlauben …",@"allow:"],@[@"Ladebalken im Factorio-Fenster erkennen …",@"screen:"],@[@"Beenden",@"quit:"]]){
 NSMenuItem *entry=[menu addItemWithTitle:pair[0] action:NSSelectorFromString(pair[1]) keyEquivalent:@""];
 entry.target=ctl;}
 item.menu=menu;tick();
 [NSTimer scheduledTimerWithTimeInterval:1.0/40.0 repeats:YES block:^(NSTimer *timer){tick();}];
 [NSApp run];}return 0;}
