import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { cert, getApps, initializeApp, type App } from 'firebase-admin/app';
import { getMessaging, type Messaging } from 'firebase-admin/messaging';

export interface FcmPushPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

export interface FcmMulticastResult {
  successCount: number;
  failureCount: number;
  providerMessageId: string | null;
  invalidTokens: string[];
  errorMessage: string | null;
  dryRun: boolean;
}

const INVALID_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/mismatched-credential',
]);

const FCM_BATCH_SIZE = 500;

@Injectable()
export class FirebaseService implements OnModuleInit {
  private readonly logger = new Logger(FirebaseService.name);
  private app: App | null = null;
  private messaging: Messaging | null = null;

  constructor(private readonly configService: ConfigService) {}

  onModuleInit(): void {
    const projectId = this.configService
      .get<string>('FIREBASE_PROJECT_ID')
      ?.trim();
    const clientEmail = this.configService
      .get<string>('FIREBASE_CLIENT_EMAIL')
      ?.trim();
    const rawPrivateKey = this.configService.get<string>(
      'FIREBASE_PRIVATE_KEY',
    );

    if (!projectId || !clientEmail || !rawPrivateKey?.trim()) {
      this.logger.warn(
        'Thiếu cấu hình FIREBASE_PROJECT_ID / FIREBASE_CLIENT_EMAIL / FIREBASE_PRIVATE_KEY; FirebaseService đang chạy ở chế độ dry-run (chỉ ghi log, không gửi push thật).',
      );
      return;
    }

    const privateKey = rawPrivateKey.replace(/\\n/g, '\n');
    const existing = getApps().find(
      (item) => item.name === 'smart-grocery-fcm',
    );
    this.app =
      existing ??
      initializeApp(
        {
          credential: cert({ projectId, clientEmail, privateKey }),
        },
        'smart-grocery-fcm',
      );
    this.messaging = getMessaging(this.app);
    this.logger.log(
      `Đã khởi tạo Firebase Admin Messaging cho project ${projectId}`,
    );
  }

  isConfigured(): boolean {
    return this.messaging !== null;
  }

  /**
   * Gửi thông báo tới danh sách token FCM (tự chia lô 500 token theo giới hạn của FCM).
   * Khi chưa cấu hình Firebase, chạy dry-run để không chặn luồng phát triển / kiểm thử.
   */
  async sendMulticast(
    tokens: string[],
    payload: FcmPushPayload,
  ): Promise<FcmMulticastResult> {
    if (tokens.length === 0) {
      return {
        successCount: 0,
        failureCount: 0,
        providerMessageId: null,
        invalidTokens: [],
        errorMessage: 'Không có token thiết bị nào để gửi',
        dryRun: !this.messaging,
      };
    }

    if (!this.messaging) {
      this.logger.log(
        `[FCM dry-run] Gửi tới ${tokens.length} thiết bị | title="${payload.title}" | body="${payload.body}"`,
      );
      return {
        successCount: tokens.length,
        failureCount: 0,
        providerMessageId: `dry-run-${Date.now()}`,
        invalidTokens: [],
        errorMessage: null,
        dryRun: true,
      };
    }

    let successCount = 0;
    let failureCount = 0;
    let firstMessageId: string | null = null;
    const invalidTokens: string[] = [];
    const errors: string[] = [];

    for (let offset = 0; offset < tokens.length; offset += FCM_BATCH_SIZE) {
      const batchTokens = tokens.slice(offset, offset + FCM_BATCH_SIZE);
      try {
        const response = await this.messaging.sendEachForMulticast({
          tokens: batchTokens,
          notification: {
            title: payload.title,
            body: payload.body,
          },
          data: payload.data,
        });

        successCount += response.successCount;
        failureCount += response.failureCount;

        response.responses.forEach((item, index) => {
          if (item.success) {
            if (!firstMessageId && item.messageId) {
              firstMessageId = item.messageId;
            }
            return;
          }
          const code = item.error?.code;
          const message = item.error?.message ?? 'Unknown FCM error';
          if (code && INVALID_TOKEN_CODES.has(code)) {
            invalidTokens.push(batchTokens[index]);
          }
          if (errors.length < 3) {
            errors.push(code ? `${code}: ${message}` : message);
          }
        });
      } catch (error) {
        failureCount += batchTokens.length;
        const message = error instanceof Error ? error.message : String(error);
        if (errors.length < 3) {
          errors.push(message);
        }
        this.logger.error(`Lỗi gửi multicast FCM: ${message}`);
      }
    }

    return {
      successCount,
      failureCount,
      providerMessageId: firstMessageId,
      invalidTokens,
      errorMessage:
        successCount === 0 && errors.length > 0 ? errors.join('; ') : null,
      dryRun: false,
    };
  }
}
