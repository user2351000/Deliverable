# GitHub Actions リモートデスクトップ

GitHub Actions でデスクトップ環境と Chrome をブラウザから利用するリポジトリです。

## 利用方法

### 1. リポジトリをコピーする

1.  [![Use this template](https://img.shields.io/badge/Use%20this%20template-2ea44f?style=for-the-badge&logo=github&logoColor=white)](https://github.com/user2351000/chrome-github-actions-/generate)
このボタンをクリックします。
2. GitHub のリポジトリ作成画面が開きます。
3. **Owner** で自分のアカウントを選択します。
4. **Repository name** に任意のリポジトリ名を入力します。
5. **Create repository** をクリックします。
6. 作成された自分のリポジトリを開きます。

### 2. Chromeを起動する

1. 自分のリポジトリページで **Actions** を開きます。
2. **Chrome** をクリックします。
3. **Run workflow** を押して起動します。
4. 実行中のジョブを開き、ログから `https://<ランダム文字列>.trycloudflare.com` を探します。
5. URLをブラウザで開くと、デスクトップ環境が表示されます。
6. デスクトップのアプリ一覧から Chrome を起動します。

### 3. 停止方法

停止するときは次の操作を行います。

停止方法はあるけど6時間で自動で切れる&自動で保存なので放置

ジョブを手動でキャンセルすることでも停止できます。

## Cloudflare URLをChromebookへ通知

Chrome起動後、生成されたCloudflare URLをTelegramへプッシュ通知します。ページを開き続ける必要はありません。

### 1. Telegram Botを作成

1. Telegramで `@BotFather` を開く
2. `/newbot` を送信
3. Bot名とユーザー名を設定
4. 発行されたBotトークンをメモする

### 2. Chat IDを取得

1. 作成したBotを開いて `/start` を送信
2. ブラウザで `https://api.telegram.org/bot<Botトークン>/getUpdates` を開く
3. 表示された `chat.id` の数字をメモする

グループへ通知する場合は、まずBotをグループへ追加し、メッセージを送ってからグループの `chat.id` を取得します。

### 3. GitHub Secretsを登録

リポジトリの **Settings → Secrets and variables → Actions → Repository secrets** に以下を登録してください。

| Secret名 | 内容 |
|---|---|
| `TELEGRAM_BOT_TOKEN` | BotFatherで発行されたトークン |
| `TELEGRAM_CHAT_ID` | 個人またはグループのChat ID |

TelegramアプリをChromebookにインストール、またはChromeのTelegram Webを使えば通知とCloudflare URLを確認できます。

## Chrome プロファイル

Chromeのみ、ログイン状態を次回の実行に引き継ぐ機能があります。

利用には、リポジトリの **Settings → Secrets and variables → Actions → Repository secrets** で `CHROME_STATE_ENCRYPTION_KEY` を登録してください。

キーは次のサイトなどで生成できます。

[![ここを クリック](https://img.shields.io/badge/Generate-Base64-blue?style=for-the-badge)](https://generate-random.org/base64-string)

出力された32バイトのBase64文字列をそのままシークレット値に設定します。

**実行ごとにキーを変更しないでください。**

## Ubuntu KDE の設定保存

Ubuntu KDEワークフローでは `/config` 全体を暗号化してActions Cacheへ保存し、次回起動時に復元します。KDEのユーザー設定に加え、ブラウザーのCookieやログイン状態など `/config` 内のデータも引き継がれます。サイト側のセッション期限や再認証要求により、ログインが維持されない場合はあります。キャッシュはGitHub Actionsのキャッシュ保持期限・容量制限の対象です。

有効化するには、`openssl rand -hex 32` で鍵を生成し、出力を `KDE_STATE_ENCRYPTION_KEY` というRepository secretとして登録してください。鍵を変更すると、以前のキャッシュは復号できなくなります。
