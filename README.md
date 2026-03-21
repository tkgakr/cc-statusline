# Claude Code Status Line

Claude Code の下部に表示されるカスタムステータスラインスクリプトです。
現在のフォルダパス、Git リポジトリ情報、コンテキストウィンドウの使用状況、レートリミットを 3 行で表示します。

## 表示内容

```
📂 ~/path/to/directory
🐙 repo-name 🌿 branch-name
[Model] ██████░░░░ 60% | 5h ██░░░░░░░░ 23% @21:50 | 7d ███████░░░ 71% @Tue, 08:06
```

| 行 | 内容 |
| --- | --- |
| 1 行目 | 現在の作業ディレクトリ（`~` 始まり） |
| 2 行目 | Git リポジトリ名とブランチ名（Git リポジトリ内の場合のみ） |
| 3 行目 | モデル名 + コンテキストウィンドウ使用率 + レートリミット（5h / 7d） |

レートリミットは Claude.ai Pro/Max アカウントでセッション開始後に表示されます。各ウィンドウのリセット時刻を `@hh:mm`（5h）および `@day, hh:mm`（7d）で表示します。

プログレスバーは使用率に応じて色が変化します:

- **緑**: 70% 未満
- **黄**: 70〜89%
- **赤**: 90% 以上

## 前提条件

- [jq](https://jqlang.github.io/jq/) (JSON パーサー)
- Git

## セットアップ

### 1. スクリプトを配置

`statusline.sh` を `~/.claude/` にコピーし、実行権限を付与します。

```bash
cp statusline.sh ~/.claude/statusline.sh
chmod +x ~/.claude/statusline.sh
```

### 2. 設定ファイルを編集

`~/.claude/settings.json` に以下を追加します。

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.claude/statusline.sh"
  }
}
```

必要に応じて `padding` で水平方向の余白を調整できます。

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.claude/statusline.sh",
    "padding": 2
  }
}
```

設定は自動的に再読み込みされますが、反映は Claude Code との次のやり取り時になります。

### 3. 動作確認

モック入力でスクリプトを単体テストできます。

```bash
echo '{"model":{"display_name":"Opus"},"workspace":{"current_dir":"/Users/you/project"},"context_window":{"used_percentage":42},"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":1742561400},"seven_day":{"used_percentage":71.2,"resets_at":1742857600}}}' | ~/.claude/statusline.sh
```

## ステータスラインの仕組み

Claude Code はステータスラインスクリプトを実行し、**stdin 経由で JSON セッションデータ**をパイプします。スクリプトは JSON を読み取り、必要な情報を抽出して **stdout** に出力します。

- 新しいアシスタントメッセージの後、パーミッションモードの変更時、vim モードの切り替え時に更新されます
- ステータスラインはローカルで実行され、API トークンを消費しません

## カスタマイズ

このスクリプトをベースに自由にカスタマイズできます。例:

- コスト表示の追加 (`cost.total_cost_usd`)
- セッション経過時間の追加 (`cost.total_duration_ms`)
- クリック可能なリンク (OSC 8 エスケープシーケンス)
- Git のステージング/変更ファイル数の表示
- レートリミットのリセット時刻表示形式の変更（`format_day_hhmm` 関数を編集）

利用可能なデータフィールド等、詳細は [公式ドキュメント](https://code.claude.com/docs/ja/statusline) を参照してください。

## 無効化

`~/.claude/settings.json` から `statusLine` フィールドを削除するか、Claude Code 内で `/statusline delete` を実行します。

## 参考

- [Claude Code ステータスラインドキュメント](https://code.claude.com/docs/ja/statusline)
