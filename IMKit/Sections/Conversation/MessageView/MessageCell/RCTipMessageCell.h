//
//  RCTipMessageCell.h
//  RongIMKit
//
//  Created by xugang on 15/1/29.
//  Copyright (c) 2015年 RongCloud. All rights reserved.
//

#import "RCMessageBaseCell.h"

@interface TipExtraItem: NSObject
@property (nonatomic, copy) NSString *message;
@property (nonatomic, assign) NSInteger textSize;
@property (nonatomic, assign) NSInteger textColor;
@end
@interface TipExtra : NSObject
@property (nonatomic, assign) NSInteger textSize;
@property (nonatomic, strong) NSArray<TipExtraItem*> *args;
@property (nonatomic, assign) NSInteger textColor;
@end

/// 提示消息Cell
@interface RCTipMessageCell : RCMessageBaseCell

/// 提示的Label
@property (strong, nonatomic) RCTipLabel *tipMessageLabel;

/*!
 设置当前消息Cell的数据模型

 - Parameter model: 消息Cell的数据模型
 */
- (void)setDataModel:(RCMessageModel *)model;

@end
