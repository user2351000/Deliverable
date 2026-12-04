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
4. 実行中のジョブを開き、SummaryまたはログからデスクトップURLと停止URLを確認します。
5. デスクトップURLをブラウザで開くと、デスクトップ環境が表示されます。
6. デスクトップのアプリ一覧から Chrome を起動します。

### 3. 停止方法

Actionsログに表示される停止URLを開くと、セッションを正常終了します。起動から5時間50分後にも自動で正常終了します。どちらの場合も保存処理の後にワークフローが `completed` になります。Actions画面の **Cancel workflow** で停止すると、保存処理が成功しても実行結果はキャンセル扱いになります。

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
