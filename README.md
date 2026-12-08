<img src="blob:chrome-untrusted://media-app/1e67fafc-470a-462c-a9c9-38116ad7223a" alt="ChromeとGitHubのロゴバナー.png"/><img width="2172" height="310" alt="image" src="https://github.com/user-attachments/assets/ffd91aae-588f-4307-b4f4-e5ac3b0fe6f7" />




# GitHub Actions リモートデスクトップ

GitHub Actions でデスクトップ環境と Chrome をブラウザから利用するリポジトリです。

## 利用方法

### 1. リポジトリをコピーする

1.  [![Use this template](https://img.shields.io/badge/Use%20this%20template-2ea44f?style=for-the-badge&logo=github&logoColor=white)](https://github.com/user2351000/Ubuntu-KDE-kansei/generate)
このボタンをクリックします。
2. GitHub のリポジトリ作成画面が開きます。
3. **Repository name** に任意のリポジトリ名を入力します。
4. **Create repository** をクリックします。
5. 作成された自分のリポジトリを開きます。

### 2. Chromeを起動する

1. 自分のリポジトリページで **Actions** を開きます。
2. **Chrome** をクリックします。
3. **Run workflow** を押して起動します。
4. 実行中のジョブを開き、ログから `https://<ランダム文字列>.trycloudflare.com` を探します。
5. デスクトップURLをブラウザで開くと、デスクトップ環境が表示されます。
6. デスクトップのアプリ一覧から Chrome を起動します。

### 3. 停止方法

停止するときはActions画面からワークフローをキャンセルできます。プロファイル保存機能があるワークフローでは、キャンセル後に保存処理も実行されますが、実行結果は `cancelled` と表示されます。

## Chrome プロファイル

Chromeワークフローでは `/config` 全体を次回の実行に引き継ぎます。ブラウザ設定、Cookie、ログイン状態など、このディレクトリ内のファイルとサブディレクトリが対象です。

キャッシュはGitHub Actionsのキャッシュ保持期限・容量制限の対象です。リポジトリにアクセスできるユーザーはキャッシュ内のデータにアクセスできるため、機密データを扱う場合はプライベートリポジトリを使用してください。

## Desktop / Firefox / Ubuntu KDE の設定

DesktopとFirefoxのワークフローも `/config` 全体を復元・保存します。Ubuntu KDEでは暗号化した `/config` 全体を保存します。いずれもユーザー設定や、`/config` 内に作成したファイル・ディレクトリが対象です。OS自体や `/config` の外に作成したデータは保存されません。

DesktopとFirefoxのキャッシュは暗号化されません。機密データを扱う場合はプライベートリポジトリを使用してください。保存データはGitHub Actionsのキャッシュ保持期限・容量制限の対象です。

Ubuntu KDEの利用には、`openssl rand -hex 32` で鍵を生成し、出力を `KDE_STATE_ENCRYPTION_KEY` というRepository secretとして登録してください。鍵を変更すると、以前のキャッシュは復号できなくなります。サイト側のセッション期限や再認証要求により、ログインが維持されない場合はあります。
