//
//  RCTipMessageNtfCell.h
//  FZHDConsult
//
//  Created by cll on 2026/1/4.
//

#import "RCMessageBaseCell.h"

NS_ASSUME_NONNULL_BEGIN

@interface RCTipMessageNtfCell : RCMessageBaseCell

/// 提示的Label
@property (strong, nonatomic) RCTipLabel *tipMessageLabel;

/*!
 设置当前消息Cell的数据模型

 - Parameter model: 消息Cell的数据模型
 */
- (void)setDataModel:(RCMessageModel *)model;

@end

NS_ASSUME_NONNULL_END
