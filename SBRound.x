#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <string.h>
#include "Common.h"

static BOOL pnbPill = NO, pnbLock = NO, pnbCover = NO;
static CGFloat const kPNBLockRadius = 38.0;

static inline BOOL PNBHas(const char *n, const char *k) { return n && strstr(n, k) != NULL; }

static inline BOOL PNBIsVolumeHUD(const char *n) {
    return PNBHas(n, "VolumeHUD") || PNBHas(n, "VolumeView") || PNBHas(n, "HUDView");
}

// 原样保留：通知中心圆角靠它，别动
static inline BOOL PNBIsLockPanel(const char *n) {
    if (!n) return NO;
    if (PNBHas(n,"Flashlight") || PNBHas(n,"Camera") || PNBHas(n,"Button") || PNBHas(n,"Knob")) return NO;
    return PNBHas(n,"LockScreen") || PNBHas(n,"Panel") || PNBHas(n,"Wallpaper");
}

// 只用于排除几何误伤，不挡 byName 命中
static inline BOOL PNBIsSystemBar(const char *n) {
    if (!n) return NO;
    return PNBHas(n,"StatusBar") || PNBHas(n,"NavigationBar") || PNBHas(n,"Toolbar") ||
           PNBHas(n,"Slider") || PNBHas(n,"Progress") || PNBHas(n,"Track") ||
           PNBHas(n,"TableView") || PNBHas(n,"CollectionView") ||
           PNBHas(n,"UILabel") || PNBHas(n,"UIImageView") || PNBHas(n,"UIButton") ||
           PNBHas(n,"Backdrop") || PNBHas(n,"TextField") || PNBHas(n,"Segmented");
}

// 细长浮条：竖条/横条都认；不依赖 self.window、不 convertRect
static inline BOOL PNBIsHUDShape(CGFloat w, CGFloat h) {
    CGFloat mn = MIN(w, h), mx = MAX(w, h);
    if (mn < 16.0 || mn > 84.0) return NO;
    if (mx < 90.0 || mx > 420.0) return NO;
    if (mx < mn * 1.8) return NO;
    return YES;
}

static void PNBRound(id self) {
    if (!pnbPill && !pnbLock) return;
    UIView *v = (UIView *)self;
    const char *n = class_getName(object_getClass(v));
    CGFloat w = CGRectGetWidth(v.bounds), h = CGRectGetHeight(v.bounds);
    if (w <= 0 || h <= 0) return;

    BOOL lockHit = pnbLock && PNBIsLockPanel(n);
    BOOL byName  = PNBIsVolumeHUD(n);
    BOOL byGeo   = !PNBIsSystemBar(n) && PNBIsHUDShape(w, h);
    BOOL pillHit = pnbPill && !lockHit && (byName || byGeo);

    CALayer *l = v.layer;
    if (pillHit) {
        l.cornerRadius  = MIN(w, h) / 2.0;
        l.cornerCurve   = kCACornerCurveContinuous;
        l.masksToBounds = YES;
    } else if (lockHit) {
        l.cornerRadius  = kPNBLockRadius;
        l.cornerCurve   = kCACornerCurveContinuous;
        l.masksToBounds = YES;
    }
}

%ctor {
    pnbPill  = PNBBool(PNB_KEY_PILL,  YES);
    pnbLock  = PNBBool(PNB_KEY_LOCK,  YES);
    pnbCover = PNBBool(PNB_KEY_COVER, NO);
}

%hook UIView
- (void)layoutSubviews  { %orig; PNBRound(self); }
- (void)didMoveToWindow { %orig; PNBRound(self); }
%end

// ④ 占位，16.3.1 未 dump，仍静默不生效
@class CSCoverSheetViewController;
%hook CSCoverSheetViewController
- (void)dismissAnimated:(BOOL)animated withCompletion:(id)completion {
    if (pnbCover) {
        UIView *v = [(UIViewController *)self view];
        if (v) { v.alpha = 0.92; v.transform = CGAffineTransformMakeScale(0.92, 0.92); }
    }
    %orig;
}
%end
