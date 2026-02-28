//
//  RCHQVoiceMessageCell.m
//  RongIMKit
//
//  Created by Zhaoqianyu on 2019/5/20.
//  Copyright © 2019 RongCloud. All rights reserved.
//

#import "RCHQVoiceMessageCell.h"
#import "RCIM.h"
#import "RCKitCommonDefine.h"
#import "RCKitUtility.h"
#import "RCVoicePlayer.h"
#import "RCHQVoiceMsgDownloadManager.h"
#import "RCHQVoiceMsgDownloadInfo.h"
#import "RCMessageCellTool.h"

#import "MessageTypeExtra.h"
#import "MessageQuestionOrderConfirm.h"
#import "VoiceToTextView.h"

static NSTimer *hq_previousAnimationTimer = nil;
static UIImageView *hq_previousPlayVoiceImageView = nil;
static RCMessageDirection hq_previousMessageDirection;
static long hq_messageId = 0;

#define Voice_Height 40
#define voice_Unread_View_Width 8
#define Play_Voice_View_Width 16
@interface RCMessageCell()
- (void)messageContentViewFrameDidChanged;
@end

@interface RCHQVoiceMessageCell () <RCVoicePlayerObserver>
@property (nonatomic) CGSize voiceViewSize;
@property (nonatomic, strong) NSTimer *animationTimer;
@property (nonatomic) int animationIndex;
@property (nonatomic, strong) RCVoicePlayer *voicePlayer;
@property (nonatomic, strong) MessageQuestionOrderConfirm *questionView;
//转文字
@property (nonatomic, strong) VoiceToTextView *voiceTextView;
@property (nonatomic, strong) UIView *voiceLoadingView;
@property (nonatomic, strong) UIButton *changeTextButton;
@end

@implementation RCHQVoiceMessageCell
#pragma mark - Life Cycle

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self initialize];
    }
    return self;
}

- (id)initWithCoder:(NSCoder *)aDecoder {
    self = [super initWithCoder:aDecoder];
    if (self) {
        [self initialize];
    }
    return self;
}

- (void)dealloc {
    [self disableCurrentAnimationTimer];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - Super Methods

+ (CGSize)sizeForMessageModel:(RCMessageModel *)model
      withCollectionViewWidth:(CGFloat)collectionViewWidth
         referenceExtraHeight:(CGFloat)extraHeight {
    
    CGFloat __messagecontentview_height = Voice_Height;
    if (__messagecontentview_height < RCKitConfigCenter.ui.globalMessagePortraitSize.height) {
        __messagecontentview_height = RCKitConfigCenter.ui.globalMessagePortraitSize.height;
    }
    __messagecontentview_height += extraHeight;
    
    //MARK: 融云修改，语音的高度
    if ([NSString isNotEmpty:model.content.extra]) {
        //MARK: 融云，有附加字段的情况
        MessageTypeExtra *extraModel = [MessageTypeExtra yy_modelWithJSON:model.content.extra];
        if ([extraModel.contentType isEqualToString:@"QuestionOrderConfirm"]) {
            //MARK:  融云，回答问题的消息
            MessageTypeQuestionConfirmModel *modelQuestion = [MessageTypeQuestionConfirmModel yy_modelWithJSON:extraModel.content];
            if (modelQuestion.questionOrderInfo != nil) {
                CGSize questionSize = [MessageQuestionOrderConfirm getContentSizeFromTeacher:modelQuestion];
                if (questionSize.height > 0) {
                    model.questionSize = questionSize;
                }
//                return CGSizeMake(collectionViewWidth, __messagecontentview_height + questionSize.height + 10);
                __messagecontentview_height = __messagecontentview_height + questionSize.height + 10;
            }
        }
    }
    
    //MARK: 融云修改, 音频转文字
    if (model.showVoiceText == YES) {
        __messagecontentview_height += 6;
        if (model.loadingVoiceText == YES) {
            __messagecontentview_height += 34;
        } else {
            CGSize size = [VoiceToTextView getSize:model.voiceText maxSize:CGSizeMake(240, CGFLOAT_MAX)];
            model.voiceTextSize = size;
            __messagecontentview_height += size.height;
        }
    }
    
    return CGSizeMake(collectionViewWidth, __messagecontentview_height);
}
  

- (void)setDataModel:(RCMessageModel *)model {
    [super setDataModel:model];
    [self resetAnimationTimer];

    RCHQVoiceMessage *voiceMessage = (RCHQVoiceMessage *)model.content;
    
    //MARK: 融云修改，语音的高度
    if ([NSString isNotEmpty:model.content.extra]) {
        MessageTypeExtra *extraModel = [MessageTypeExtra yy_modelWithJSON:model.content.extra];
        if ([extraModel.contentType isEqualToString:@"QuestionOrderConfirm"]) {
            MessageTypeQuestionConfirmModel *modelQuestion = [MessageTypeQuestionConfirmModel yy_modelWithJSON:extraModel.content];
            self.model.modelQuestion = modelQuestion;
        }
    }
    [self setMessageInfo:voiceMessage];
    [self updateSubViewsLayout:voiceMessage];
    [self updateVoiceDownloadStatusView:voiceMessage];
}


#pragma mark - Public API
- (void)playVoice {

    RCHQVoiceMessage *voiceMessage = (RCHQVoiceMessage *)self.model.content;

    if (self.voiceUnreadTagView) {
        self.voiceUnreadTagView.hidden = YES;
        [self.voiceUnreadTagView removeFromSuperview];
        self.voiceUnreadTagView = nil;
        self.changeTextButton.hidden = YES;
    }
    if (voiceMessage.localPath.length > 0) {
        [self.model.receivedStatusInfo markAsListened];
        [[RCCoreClient sharedCoreClient] setMessageReceivedStatus:self.model.messageId
                                               receivedStatusInfo:self.model.receivedStatusInfo
                                                       completion:nil];
    }
    [self disablePreviousAnimationTimer];

    if (self.model.messageId == hq_messageId) {
        if (self.voicePlayer.isPlaying) {
            [self.voicePlayer stopPlayVoice];
            [self startDestruct];
        } else {
            [self startPlayingVoiceData];
            [self stopDestruct];
        }
    } else {
        [self startPlayingVoiceData];
        [self stopDestruct];
    }
}

- (void)stopPlayingVoice {
    if (self.model.messageId == hq_messageId) {
        if (self.voicePlayer.isPlaying) {
            [self stopPlayingVoiceData];
            [self disableCurrentAnimationTimer];
        }
    }
}

#pragma mark - RCVoicePlayerObserver
- (void)PlayerDidFinishPlaying:(BOOL)isFinish {
    if (isFinish) {
        [self disableCurrentAnimationTimer];
    }
}

- (void)audioPlayerDecodeErrorDidOccur:(NSError *)error {
    [self disableCurrentAnimationTimer];
}

#pragma mark - 阅后即焚

- (void)startDestruct {
    RCHQVoiceMessage *voiceMessage = (RCHQVoiceMessage *)self.model.content;
    if (self.model.messageDirection == MessageDirection_RECEIVE && voiceMessage.destructDuration > 0) {
        [[RCCoreClient sharedCoreClient]
            messageBeginDestruct:[[RCCoreClient sharedCoreClient] getMessage:self.model.messageId]];
    }
}

- (void)stopDestruct {
    RCHQVoiceMessage *voiceMessage = (RCHQVoiceMessage *)self.model.content;
    if (self.model.messageDirection == MessageDirection_RECEIVE && voiceMessage.destructDuration > 0) {
        [[RCCoreClient sharedCoreClient]
            messageStopDestruct:[[RCCoreClient sharedCoreClient] getMessage:self.model.messageId]];
        if ([self respondsToSelector:@selector(messageDestructing)]) {
            [self performSelector:@selector(messageDestructing) withObject:nil afterDelay:NO];
        }
    }
}

#pragma mark - Notification

- (void)registerNotification{
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(resetActiveEventInBackgroundMode)
                                                 name:UIApplicationDidEnterBackgroundNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(resetByExtensionModelEvents)
                                                 name:@"RCKitExtensionModelResetVoicePlayingNotification"
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(stopPlayingVoiceDataIfNeed:)
                                                 name:@"kNotificationStopVoicePlayer"
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateDownloadStatus:)
                                                 name:RCHQDownloadStatusChangeNotify
                                               object:nil];
}

- (void)playVoiceNotification:(NSNotification *)notification {
    long messageId = [notification.object longValue];
    if (messageId == self.model.messageId) {
        [self playVoice];
    }
}

- (void)updateDownloadStatus:(NSNotification *)noti {
    RCHQVoiceMsgDownloadInfo *info = noti.object;
    if (info.hqVoiceMsg.messageId == self.model.messageId) {
        RCHQDownloadStatus status = info.status;
        if (status == RCHQDownloadStatusDownloading || status == RCHQDownloadStatusWaiting) {
            [self.voiceUnreadTagView setHidden:YES];
            [self indicatorAnimating];
            [self hideFailedStatusView];
        } else if (status == RCHQDownloadStatusFailed) {
            [self.voiceUnreadTagView setHidden:YES];
            [self indicatorHiding];
            [self showFailedStatusView];
        } else if (status == RCHQDownloadStatusSuccess) {
            ((RCHQVoiceMessage *)self.model.content).localPath =
                ((RCHQVoiceMessage *)info.hqVoiceMsg.content).localPath;
            [self indicatorHiding];
            [self hideFailedStatusView];
            if (MessageDirection_RECEIVE == self.model.messageDirection) {
                [self.voiceUnreadTagView setHidden:NO];
            }
        }
        self.changeTextButton.hidden = self.voiceUnreadTagView.hidden;
    }
}

#pragma mark - Private Methods

- (void)initialize {
    [self showBubbleBackgroundView:YES];
    
    [self.messageContentView addSubview:self.playVoiceView];
    [self.messageContentView addSubview:self.voiceDurationLabel];
    
    [self registerNotification];
}

+ (RCMessage *)converetMsgModelToMsg:(RCMessageModel *)msgModel {
    RCMessage *msg = RCMessage.new;
    msg.targetId = msgModel.targetId;
    msg.messageId = msgModel.messageId;
    msg.messageUId = msgModel.messageUId;
    msg.content = msgModel.content;
    msg.conversationType = msgModel.conversationType;
    msg.messageDirection = msgModel.messageDirection;
    msg.sentTime = msgModel.sentTime;
    msg.sentStatus = msgModel.sentStatus;
    msg.objectName = msgModel.objectName;
    msg.readReceiptInfo = msgModel.readReceiptInfo;
    msg.receivedTime = msgModel.receivedTime;
    msg.extra = msgModel.extra;
    msg.senderUserId = msgModel.senderUserId;
    return msg;
}

- (void)resetAnimationTimer{
    if (hq_messageId == self.model.messageId) {
        if ((self.voicePlayer.isPlaying)) {
            [self disableCurrentAnimationTimer];
            [self enableCurrentAnimationTimer];
        }
    } else {
        [self disableCurrentAnimationTimer];
    }
}

- (void)setMessageInfo:(RCHQVoiceMessage *)voiceMessage{
    if (voiceMessage) {
        self.voiceDurationLabel.text = [NSString stringWithFormat:@"%ld''", voiceMessage.duration];
    } else {
        DebugLog(@"[RongIMKit]: RCMessageModel.content is NOT RCHQVoiceMessage object");
    }
}

- (CGFloat)getBubbleWidth:(long)duration{
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CGFloat audioBubbleWidth =
        kAudioBubbleMinWidth +
        (kAudioBubbleMaxWidth - kAudioBubbleMinWidth) * duration / RCKitConfigCenter.message.maxVoiceDuration;
#pragma clang diagnostic pop
    audioBubbleWidth = audioBubbleWidth > kAudioBubbleMaxWidth ? kAudioBubbleMaxWidth : audioBubbleWidth;
    return audioBubbleWidth;
}

- (void)updateSubViewsLayout:(RCHQVoiceMessage *)voiceMessage{
    CGFloat audioBubbleWidth = [self getBubbleWidth:voiceMessage.duration];
    CGSize size = self.messageContentView.contentSize;
    size.width = audioBubbleWidth;
    if (size.height < RCKitConfigCenter.ui.globalMessagePortraitSize.height) {
        size.height = RCKitConfigCenter.ui.globalMessagePortraitSize.height;
    }
//    self.messageContentView.contentSize = size;
    CGFloat voiceHeight = size.height;
    
    //MARK:  融云修改
    voiceHeight = Voice_Height;
    if (voiceHeight < RCKitConfigCenter.ui.globalMessagePortraitSize.height) {
        voiceHeight = RCKitConfigCenter.ui.globalMessagePortraitSize.height;
    }
    self.bubbleSize = CGSizeMake(audioBubbleWidth, voiceHeight);
//    NSLog(@"======= bubbleSize = %@",NSStringFromCGSize(self.bubbleSize));
    self.messageContentView.contentSize = CGSizeMake(size.width, voiceHeight);
    
    
    if ([RCKitUtility isRTL]) {
        if (self.model.messageDirection == MessageDirection_SEND) {
            self.playVoiceView.image = @"chat_message_bubble_icon3".toImage;// RCResourceImage(@"from_voice_3_dark");
//            [self.voiceDurationLabel setTextColor:[RCKitUtility generateDynamicColor:HEXCOLOR(0x111f2c) darkColor:RCMASKCOLOR(0xffffff, 0.8)]];
            [self.voiceDurationLabel setTextColor:UIColor.color_textWhite];
            self.voiceDurationLabel.textAlignment = NSTextAlignmentLeft;
            self.playVoiceView.frame = CGRectMake(12, (voiceHeight - Play_Voice_View_Width)/2, Play_Voice_View_Width, Play_Voice_View_Width);
            self.voiceDurationLabel.frame = CGRectMake(CGRectGetMaxX(self.playVoiceView.frame) + 8, 0, audioBubbleWidth - (CGRectGetMaxX(self.playVoiceView.frame) + 8), voiceHeight);
        } else {
            self.voiceDurationLabel.textAlignment = NSTextAlignmentRight;
            self.playVoiceView.frame = CGRectMake(self.messageContentView.frame.size.width-12-Play_Voice_View_Width, (voiceHeight - Play_Voice_View_Width)/2, Play_Voice_View_Width, Play_Voice_View_Width);
            self.voiceDurationLabel.frame = CGRectMake(12, 0, CGRectGetMinX(self.playVoiceView.frame) - 20, voiceHeight);
//            [self.voiceDurationLabel setTextColor:RCDYCOLOR(0x111f2c, 0x040A0F)];
            [self.voiceDurationLabel setTextColor:UIColor.color_textWhite];
            self.playVoiceView.image = @"chat_message_bubble2_icon3".toImage;// RCResourceImage(@"to_voice_3_dark");
        }
    } else {
        //普通布局进入这里.
        if (self.model.messageDirection == MessageDirection_SEND) {
            //自己发的
            self.voiceDurationLabel.textAlignment = NSTextAlignmentRight;
            self.playVoiceView.frame = CGRectMake(self.messageContentView.frame.size.width-12-Play_Voice_View_Width, (voiceHeight - Play_Voice_View_Width)/2, Play_Voice_View_Width, Play_Voice_View_Width);
            self.voiceDurationLabel.frame = CGRectMake(12, 0, CGRectGetMinX(self.playVoiceView.frame) - 20, voiceHeight);
//            [self.voiceDurationLabel setTextColor:RCDYCOLOR(0x111f2c, 0x040A0F)];
            [self.voiceDurationLabel setTextColor:UIColor.color_textWhite];
            self.playVoiceView.image = @"chat_message_bubble2_icon3".toImage;// RCResourceImage(@"to_voice_3_dark");
        }else{
            //别人发的
            self.playVoiceView.image = @"chat_message_bubble_icon3".toImage;// RCResourceImage(@"from_voice_3_dark");
//            [self.voiceDurationLabel setTextColor:[RCKitUtility generateDynamicColor:HEXCOLOR(0x111f2c) darkColor:RCMASKCOLOR(0xffffff, 0.8)]];
            [self.voiceDurationLabel setTextColor:UIColor.color_textWhite];
            self.voiceDurationLabel.textAlignment = NSTextAlignmentLeft;
            self.playVoiceView.frame = CGRectMake(12, (voiceHeight - Play_Voice_View_Width)/2, Play_Voice_View_Width, Play_Voice_View_Width);
            self.voiceDurationLabel.frame = CGRectMake(CGRectGetMaxX(self.playVoiceView.frame) + 8, 0, audioBubbleWidth - (CGRectGetMaxX(self.playVoiceView.frame) + 8), voiceHeight);
        }
        
        WEAKSELF
        //MARK: 融云修改音频
        CGFloat otherViewLeft = self.messageContentView.pp_left+3;
        CGFloat otherViewTop = self.messageContentView.pp_bottom;
        if (self.model.showVoiceText == YES) {
            otherViewTop += 6;
            if (self.model.loadingVoiceText == YES) {
                [_voiceTextView removeFromSuperview];
                self.voiceLoadingView.frame = CGRectMake(otherViewLeft, otherViewTop, 102, 34);
                otherViewTop += 34;
                [self.baseContentView addSubview:self.voiceLoadingView];
                if (self.model.messageDirection == MessageDirection_SEND) {
                    //自己发的
                    self.voiceLoadingView.pp_right = self.messageContentView.pp_right;
                } else {
                    //别人发的
                }
            } else {
                [_voiceLoadingView removeFromSuperview];
                self.voiceTextView.frame = CGRectMake(otherViewLeft, otherViewTop, self.model.voiceTextSize.width, self.model.voiceTextSize.height);
                [self.voiceTextView displayText:self.model.voiceText isMy:self.model.messageDirection == MessageDirection_SEND action:^{
                    //MARK: 收起事件
                    [weakSelf.delegate didTapDisableVoiceText:weakSelf.model];
                }];
                otherViewTop += self.model.voiceTextSize.height;
                [self.baseContentView addSubview:self.voiceTextView];
                if (self.model.messageDirection == MessageDirection_SEND) {
                    //自己发的
                    self.voiceTextView.pp_right = self.messageContentView.pp_right;
                } else {
                    //别人发的
                }
            }
        } else {
            [_voiceLoadingView removeFromSuperview];
            [_voiceTextView removeFromSuperview];
        }
        
        otherViewTop += 10;
        //MARK: 融云修改,添加智慧卡问题等
        if (self.model.modelQuestion != nil && self.model.questionSize.height != 0) {
            //MARK:  融云修改
            CGSize questionSize = self.model.questionSize;
            self.questionView.frame = CGRectMake(otherViewLeft, otherViewTop, questionSize.width, questionSize.height);
//            self.questionView.frame = CGRectMake(self.messageContentView.pp_left+3, otherViewTop, questionSize.width, questionSize.height);
            [self.baseContentView addSubview:self.questionView];
            [self.questionView setupWithModel:self.model.modelQuestion isFromTeacher:YES];
            self.questionView.backgroundColor = self.model.messageDirection == MessageDirection_SEND ? UIColor.color_4F3F83 : UIColor.color_3B3940;
            if (self.model.messageDirection == MessageDirection_SEND) {
                //自己发的
                self.questionView.pp_right = self.messageContentView.pp_right;
            } else {
                //别人发的
            }
        } else {
            [self.questionView removeFromSuperview];
        }
         
    }
     
    self.messageContentView.contentSize =  self.messageContentView.contentSize;
    [self addVoiceUnreadTagView];
}

- (void)updateVoiceDownloadStatusView:(RCHQVoiceMessage *)voiceMessage{
    if (self.model.messageDirection == MessageDirection_SEND && self.model.sentStatus != SentStatus_SENT) {
        return;
    }
    if (voiceMessage.localPath.length <= 0) {
        RCMessage *msg = [RCHQVoiceMessageCell converetMsgModelToMsg:self.model];
        [[RCHQVoiceMsgDownloadManager defaultManager] pushVoiceMsgs:@[ msg ] priority:YES];
        if ([[RCCoreClient sharedCoreClient] getCurrentNetworkStatus] == RC_NotReachable) {
            [self indicatorHiding];
            [self showFailedStatusView];
        } else {
            [self indicatorAnimating];
        }
    } else {
        [self indicatorHiding];
        [self hideFailedStatusView];
    }
}

// todo cyenux
- (void)resetByExtensionModelEvents {
    [self stopPlayingVoiceData];
    [self disableCurrentAnimationTimer];
}

//MARK: 融云修改，未播放小红点标记
- (void)addVoiceUnreadTagView{
    RCHQVoiceMessage *voiceMessage = (RCHQVoiceMessage *)self.model.content;
    [self.voiceUnreadTagView removeFromSuperview];
    self.voiceUnreadTagView.image = nil;
    [self.voiceUnreadTagView setHidden:YES];
    CGSize size = self.messageContentView.contentSize;
    CGFloat voiceHeight = size.height;
    if (MessageDirection_RECEIVE == self.model.messageDirection) {
        CGFloat x = CGRectGetMaxX(self.messageContentView.frame) + 8;
        if ([RCKitUtility isRTL]) {
            x = CGRectGetMinX(self.messageContentView.frame) - 8 - voice_Unread_View_Width;
        }
        if (NO == self.model.receivedStatusInfo.isListened) {
            self.voiceUnreadTagView = [[RCBaseImageView alloc] initWithFrame:CGRectMake(x, self.messageContentView.frame.origin.y + (voiceHeight-voice_Unread_View_Width)/2, voice_Unread_View_Width, voice_Unread_View_Width)];
            self.voiceUnreadTagView.accessibilityLabel = @"voiceUnreadTagView";
            
            if (voiceMessage.localPath.length > 0) {
                [self.voiceUnreadTagView setHidden:NO];
            } else {
                [self.voiceUnreadTagView setHidden:YES];
            }
            [self.baseContentView addSubview:self.voiceUnreadTagView];
            self.voiceUnreadTagView.image = RCResourceImage(@"voice_unread");
            
            //MARK: 转文字按键
            [self.baseContentView addSubview:self.changeTextButton];
            [self.changeTextButton mas_remakeConstraints:^(MASConstraintMaker *make) {
                make.centerY.equalTo(self.voiceUnreadTagView);
                make.left.equalTo(self.voiceUnreadTagView.mas_right).offset(8);
                make.width.equalTo(@66);
                make.height.equalTo(@22);
            }];
            
        }
    }
    self.changeTextButton.hidden = self.voiceUnreadTagView.hidden;
}

- (void)changeTextButtonAction {
    //MARK: 转换文本
    [self.delegate didTapChangeText:self.model];
}

#pragma mark - Overwrite
- (void)messageContentViewFrameDidChanged {
    [super messageContentViewFrameDidChanged];
    if (MessageDirection_RECEIVE == self.model.messageDirection) {
        CGSize size = self.messageContentView.contentSize;
        CGFloat voiceHeight = size.height;
        if (MessageDirection_RECEIVE == self.model.messageDirection) {
            CGFloat x = CGRectGetMaxX(self.messageContentView.frame) + 8;
            if ([RCKitUtility isRTL]) {
                x = CGRectGetMinX(self.messageContentView.frame) - 8 - voice_Unread_View_Width;
            }
            if (NO == self.model.receivedStatusInfo.isListened) {
                self.voiceUnreadTagView.frame = CGRectMake(x, self.messageContentView.frame.origin.y + (voiceHeight-voice_Unread_View_Width)/2, voice_Unread_View_Width, voice_Unread_View_Width);
                
            }
        }
    }
}
#pragma mark - stop and disable timer during background mode.
- (void)resetActiveEventInBackgroundMode {
    [self stopPlayingVoiceData];
    [self disableCurrentAnimationTimer];
}

- (void)stopPlayingVoiceDataIfNeed:(NSNotification *)notification {
    long messageId = [notification.object longValue];
    if (messageId == self.model.messageId) {
        [self disableCurrentAnimationTimer];
        [self startDestruct];
    }
}


+ (NSString *)getCorrectedPath:(NSString *)localPath {
    if (localPath.length > 0) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:localPath]) {
            return localPath;
        } else {
            NSUInteger location = [localPath rangeOfString:@"Library/Caches/RongCloud"].location;
            if (location != NSNotFound) {
                NSString *relativePath = [localPath substringFromIndex:location];
                NSString *path = NSHomeDirectory();
                path = [path stringByAppendingPathComponent:relativePath];
                return path;
            } else {
                return localPath;
            }
        }
    } else {
        return nil;
    }
}

- (void)startPlayingVoiceData {
    RCMessageContent *voiceContent = [[RCCoreClient sharedCoreClient] getMessage:self.model.messageId].content;
    if (![voiceContent isKindOfClass:[RCHQVoiceMessage class]]) {
        return;
    }
    RCHQVoiceMessage *_voiceMessage =
        (RCHQVoiceMessage *)voiceContent;
    NSString *localPath = [RCHQVoiceMessageCell getCorrectedPath:_voiceMessage.localPath];
    if (localPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:localPath]) {

        /**
         *  if the previous voice message is playing, then
         *  stop it and reset the prevoius animation timer indicator
         */
        //        [self stopPlayingVoiceData];

        //        BOOL bPlay = [self.voicePlayer playVoice:[@(self.model.messageId) stringValue]
        //                                       voiceData:_voiceMessage.wavAudioData
        //                                        observer:self];
        NSError *error;
        NSData *wavAudioData =
            [[NSData alloc] initWithContentsOfFile:localPath options:NSDataReadingMappedAlways error:&error];
        //        NSData *wavAudioData = [NSData dataWithContentsOfFile:_voiceMessage.localPath];
        BOOL bPlay = [self.voicePlayer playVoice:self.model.conversationType
                                        targetId:self.model.targetId
                                       messageId:self.model.messageId
                                       direction:self.model.messageDirection
                                       voiceData:wavAudioData
                                        observer:self];
        // if failed to play the voice message, reset all indicator.
        if (!bPlay) {
            [self stopPlayingVoiceData];
        } else {
            [self enableCurrentAnimationTimer];
        }
        hq_messageId = self.model.messageId;
    } else {
        self.model.receivedStatusInfo = [[RCReceivedStatusInfo alloc] initWithReceivedStatus:0];
        self.statusContentView.hidden = NO;
        [self indicatorAnimating];
        [[RCIM sharedRCIM] downloadMediaMessage:self.model.messageId
            progress:^(int progress) {

            }
            success:^(NSString *mediaPath) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ((RCHQVoiceMessage *)self.model.content).localPath = mediaPath;
                    [self indicatorHiding];
                    [self hideFailedStatusView];
                    if (MessageDirection_RECEIVE == self.model.messageDirection) {
                        [self.voiceUnreadTagView setHidden:NO];
                        self.changeTextButton.hidden = self.voiceUnreadTagView.hidden;
                    }
                    [self startPlayingVoiceData];
                });
            }
            error:^(RCErrorCode errorCode) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self indicatorHiding];
                    [self showFailedStatusView];
                });
            }
            cancel:^{
                [self indicatorHiding];
            }];
    }
}

- (void)showFailedStatusView {
    // 无需对发送方的语音消息进行操作，发送方本地一定有音频文件
//    if (self.model.messageDirection == MessageDirection_RECEIVE) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.messageFailedStatusView) {
                self.statusContentView.hidden = NO;
                self.messageFailedStatusView.hidden = NO;
            }
        });
//    }
}

- (void)hideFailedStatusView {
    // 无需对发送方的语音消息进行操作，发送方本地一定有音频文件
//    if (self.model.messageDirection == MessageDirection_RECEIVE) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.messageFailedStatusView) {
                self.messageFailedStatusView.hidden = YES;
            }
        });
//    }
}

- (void)indicatorAnimating {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.messageActivityIndicatorView && MessageDirection_RECEIVE == self.model.messageDirection) {
            self.statusContentView.hidden = NO;
            self.messageActivityIndicatorView.hidden = NO;
            [self.messageActivityIndicatorView startAnimating];
        }
    });
}

- (void)indicatorHiding {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.messageActivityIndicatorView) {
            self.messageActivityIndicatorView.hidden = YES;
            [self.messageActivityIndicatorView stopAnimating];
        }
    });
}

- (void)stopPlayingVoiceData {
    if (self.voicePlayer.isPlaying) {
        [self.voicePlayer stopPlayVoice];
    }
}

- (void)enableCurrentAnimationTimer {
    self.animationTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                           target:self
                                                         selector:@selector(scheduleAnimationOperation)
                                                         userInfo:nil
                                                          repeats:YES];
    [[NSRunLoop currentRunLoop] addTimer:self.animationTimer forMode:NSRunLoopCommonModes];
    [self.animationTimer fire];

    hq_previousAnimationTimer = self.animationTimer;
    hq_previousPlayVoiceImageView = self.playVoiceView;
    hq_previousMessageDirection = self.model.messageDirection;
}


/**
 *  Implement the animation operation
 */
- (void)scheduleAnimationOperation {
    DebugLog(@"%s", __FUNCTION__);

    self.animationIndex++;
    NSString *playingIndicatorIndex;
    if (MessageDirection_SEND == self.model.messageDirection) {
        playingIndicatorIndex = [NSString stringWithFormat:@"chat_message_bubble2_icon%d", (self.animationIndex % 4)];
    } else {
        playingIndicatorIndex = [NSString stringWithFormat:@"chat_message_bubble_icon%d", (self.animationIndex % 4)];
    }
    DebugLog(@"playingIndicatorIndex > %@", playingIndicatorIndex);
    UIImage *image = playingIndicatorIndex.toImage ;//RCResourceImage(playingIndicatorIndex);;
    if ([RCKitUtility isRTL]) {
        image = [image imageFlippedForRightToLeftLayoutDirection];
    }
    self.playVoiceView.image = image;
}

- (void)disableCurrentAnimationTimer {
    if (self.animationTimer && [self.animationTimer isValid]) {
        [self.animationTimer invalidate];
        self.animationTimer = nil;
        self.animationIndex = 0;
    }
    UIImage *image;
    if (MessageDirection_SEND == self.model.messageDirection) {
        image = @"chat_message_bubble2_icon3".toImage;// RCResourceImage(@"to_voice_3_dark");
    } else {
        image = @"chat_message_bubble_icon3".toImage;// RCResourceImage(@"from_voice_3_dark");
    }
    if ([RCKitUtility isRTL]) {
        self.playVoiceView.image = [image imageFlippedForRightToLeftLayoutDirection];
    } else {
        self.playVoiceView.image = image;
    }
}

- (void)disablePreviousAnimationTimer {
    if (hq_previousAnimationTimer && [hq_previousAnimationTimer isValid]) {
        [hq_previousAnimationTimer invalidate];
        hq_previousAnimationTimer = nil;

        /**
         *  reset the previous playVoiceView indicator image
         */
        if (hq_previousPlayVoiceImageView) {
            if (MessageDirection_SEND == self.model.messageDirection) {
                hq_previousPlayVoiceImageView.image = @"chat_message_bubble2_icon3".toImage;// RCResourceImage(@"to_voice_3_dark");
            } else {
                hq_previousPlayVoiceImageView.image = @"chat_message_bubble_icon3".toImage;// RCResourceImage(@"from_voice_3_dark");
            }
            hq_previousPlayVoiceImageView = nil;
            hq_previousMessageDirection = 0;
        }
    }
}

#pragma mark - Getter

- (RCVoicePlayer *)voicePlayer{
    if (!_voicePlayer) {
        _voicePlayer = [RCVoicePlayer defaultPlayer];
    }
    return _voicePlayer;
}

- (RCBaseImageView *)playVoiceView{
    if (!_playVoiceView) {
        _playVoiceView = [[RCBaseImageView alloc] initWithFrame:CGRectZero];
    }
    return _playVoiceView;
}

- (UILabel *)voiceDurationLabel{
    if (!_voiceDurationLabel) {
        _voiceDurationLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _voiceDurationLabel.textAlignment = NSTextAlignmentLeft;
        _voiceDurationLabel.font = [[RCKitConfig defaultConfig].font fontOfGuideLevel];
    }
    return _voiceDurationLabel;
}

- (MessageQuestionOrderConfirm *)questionView {
    if (!_questionView) {
        _questionView = [[MessageQuestionOrderConfirm alloc] init];
    }
    return _questionView;
}

- (VoiceToTextView *)voiceTextView {
    if (!_voiceTextView) {
        _voiceTextView = [VoiceToTextView viewFromNib:@"VoiceToTextView"];
    }
    return _voiceTextView;
}

- (UIView *)voiceLoadingView {
    if (!_voiceLoadingView) {
        _voiceLoadingView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 102, 34)];
        if (self.model.messageDirection == MessageDirection_SEND) {
            //自己发的
            _voiceLoadingView.backgroundColor = UIColor.color_4F3F83;
        } else {
            _voiceLoadingView.backgroundColor = UIColor.color_3B3940;
        }
        _voiceLoadingView.xCornerRadius = 6;
        
        if (@available(iOS 13.0, *)) {
            UIActivityIndicatorView *activiy = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            activiy.color = UIColor.color_textWhite;
            [_voiceLoadingView addSubview:activiy];
            [activiy mas_makeConstraints:^(MASConstraintMaker *make) {
                make.left.equalTo(@10);
                make.centerY.equalTo(_voiceLoadingView);
                make.width.height.equalTo(@16);
            }];
            [activiy startAnimating];
            
            UILabel *label = [[UILabel alloc] init];
            label.text = @"加载中...";
            label.font = [UIFont systemFontOfSize:14];
            label.textColor = UIColor.color_textWhite;
            [_voiceLoadingView addSubview:label];
            [label mas_makeConstraints:^(MASConstraintMaker *make) {
                make.left.equalTo(activiy.mas_right).offset(10);
                make.centerY.equalTo(_voiceLoadingView);
            }];
        } else {
            UILabel *label = [[UILabel alloc] init];
            label.text = @"加载中...";
            label.font = [UIFont systemFontOfSize:14];
            label.textColor = UIColor.color_textWhite;
            [_voiceLoadingView addSubview:label];
            [label mas_makeConstraints:^(MASConstraintMaker *make) {
                make.left.equalTo(@20);
                make.centerY.equalTo(_voiceLoadingView);
            }];
        }
    }
    return _voiceLoadingView;
}

- (UIButton *)changeTextButton {
    if (!_changeTextButton) {
        _changeTextButton = [[UIButton alloc] initWithFrame:CGRectMake(0, 0, 66, 22)];
        _changeTextButton.backgroundColor = UIColor.color_item_background;
        [_changeTextButton setTitleColor:UIColor.color_textSubSubWhite forState:UIControlStateNormal];
        _changeTextButton.titleLabel.font = [UIFont systemFontOfSize:14];
        _changeTextButton.xCornerRadius = 22/2;
        [_changeTextButton setTitle:@"转文字" forState:UIControlStateNormal];
        [_changeTextButton addTarget:self action:@selector(changeTextButtonAction) forControlEvents:UIControlEventTouchUpInside];
    }
    return _changeTextButton;
}

@end
