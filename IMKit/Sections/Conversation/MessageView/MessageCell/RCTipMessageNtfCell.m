//
//  RCTipMessageNtfCell.m
//  FZHDConsult
//
//  Created by cll on 2026/1/4.
//

#import "RCTipMessageNtfCell.h"

@interface RCTipMessageNtfTextModel : NSObject
@property (nonatomic, copy) NSString *content;
@end
@implementation RCTipMessageNtfTextModel
@end

@interface RCTipMessageNtfCell () <RCAttributedLabelDelegate>

@end

@implementation RCTipMessageNtfCell
#pragma mark - Life Cycle
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self.baseContentView addSubview:self.tipMessageLabel];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setDataModel:(RCMessageModel *)model {
    [super setDataModel:model];
    RCCommandNotificationMessage *content = (RCCommandNotificationMessage*)model.content;
    if ([content.name isEqualToString:@"text"]) {
        RCTipMessageNtfTextModel *ntfModel = [RCTipMessageNtfTextModel yy_modelWithJSON:content.data];
        self.tipMessageLabel.text = ntfModel.content ?: content.data;;
        _tipMessageLabel.backgroundColor = UIColor.clearColor;
        _tipMessageLabel.textColor = HEXCOLOR(0xB2B2B2);
    } else {
        [self.tipMessageLabel setText:RCLocalizedString(@"unknown_message_cell_tip")
               dataDetectorEnabled:NO];
        _tipMessageLabel.backgroundColor = [RCKitUtility generateDynamicColor:HEXCOLOR(0xc9c9c9) darkColor:HEXCOLOR(0x232323)];
        _tipMessageLabel.textColor = RCDYCOLOR(0xffffff, 0x707070);
    }
    
//    //MARK: 融云修改 - 通知消息
//    if (content.extra != nil && content.extra.length > 5) {
//        TipExtra *extra = [TipExtra yy_modelWithJSON:content.extra];
//    }
    
    CGSize labelSize = [RCTipMessageNtfCell getTipLabelSize:model];
    self.tipMessageLabel.textAlignment = NSTextAlignmentCenter;
    self.tipMessageLabel.frame = CGRectMake((self.baseContentView.bounds.size.width - labelSize.width) / 2.0f - 5, 0, labelSize.width + 10, labelSize.height);
}

#pragma mark - Super Methods
+ (CGSize)sizeForMessageModel:(RCMessageModel *)model
      withCollectionViewWidth:(CGFloat)collectionViewWidth
         referenceExtraHeight:(CGFloat)extraHeight {
    CGFloat height = [self getTipLabelSize:model].height;
    height += extraHeight;
    return CGSizeMake(collectionViewWidth, height);
}

#pragma mark - Private Methods
+ (CGSize)getTipLabelSize:(RCMessageModel *)model{
    RCCommandNotificationMessage *content = (RCCommandNotificationMessage*)model.content;
    NSString *text = @"";
    if ([content.name isEqualToString:@"text"]) {
        RCTipMessageNtfTextModel *ntfModel = [RCTipMessageNtfTextModel yy_modelWithJSON:content.data];
        text = ntfModel.content ?: content.data;
    } else {
        text = RCLocalizedString(@"unknown_message_cell_tip");
    }
    
    CGSize textSize = [RCKitUtility getTextDrawingSize:text
                                                    font:[[RCKitConfig defaultConfig].font fontOfFourthLevel]
                                         constrainedSize:CGSizeMake([self getMaxLabelWidth], MAXFLOAT)];
    textSize = CGSizeMake(ceilf(textSize.width), ceilf(textSize.height));
    CGSize labelSize = CGSizeMake(textSize.width + 10, textSize.height + 6);
    return labelSize;
}

+ (CGFloat)getMaxLabelWidth{
    return SCREEN_WIDTH - 30 * 2;
}

- (void)reeditAction:(UITapGestureRecognizer *)gestureRecognizer {
//    if ([gestureRecognizer state] != UIGestureRecognizerStateEnded) {
//        return;
//    }
//    if ([self.delegate respondsToSelector:@selector(didTapReedit:)]) {
//        [self.delegate didTapReedit:self.model];
//    }
}

#pragma mark - Getter
- (RCTipLabel *)tipMessageLabel{
    if (!_tipMessageLabel) {
        _tipMessageLabel = [RCTipLabel greyTipLabel];
        _tipMessageLabel.delegate = self;
        _tipMessageLabel.userInteractionEnabled = YES;
        _tipMessageLabel.marginInsets = UIEdgeInsetsMake(0.5f, 0.5f, 0.5f, 0.5f);
    }
    return _tipMessageLabel;
}
 
@end
