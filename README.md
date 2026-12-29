# qfixhowm.nvim

`fuenor/qfixhowm` を **Neovim 0.10+ 向けの純 Lua アーキテクチャ**で書き直したメモ・予定・TODO管理プラグインです。

## 主な特徴

- **純 Lua コア (`vim.uv` / `vim.fs` / `vim.system`)**: レガシーな VimScript ファイル走査や外部スクリプト依存を排除し高速化。
- **howm 互換リマインダー優先度エンジン**: `@` (予定) / `!` (締切) / `+` (TODO・浮上) / `-` (覚書・沈降) / `~` (保留・周期) / `.` (完了) を完全実装。
- **Action Lock (`<CR>`)**: `{_}` タイムスタンプ打刻、`[ ]` チェックボックス切替、リマインダー種別トグル、`>>>` / `<<<` 双方向リンク、`howm://` や `https://` URL オープンに対応。
- **高速 Grep (`ripgrep` + 純 Lua フォールバック)**: `rg` がある環境では非同期 `vim.system()` で検索、ない環境でも外部依存なしで動作。
- **レガシー設定ブリッジ**: 既存の `g:howm_dir` や `g:QFixHowm_*` グローバル変数からの移行をサポート。

## インストール (`lazy.nvim`)

```lua
{
  "yourname/qfixhowm.nvim",
  cmd = { "QFixHowm" },
  keys = {
    { "g,c", "<cmd>QFixHowm new<cr>",      desc = "Howm: 新規メモ" },
    { "g,,", "<cmd>QFixHowm diary<cr>",    desc = "Howm: 今日の日記" },
    { "g,m", "<cmd>QFixHowm menu<cr>",     desc = "Howm: メニュー" },
    { "g,y", "<cmd>QFixHowm schedule<cr>", desc = "Howm: 予定一覧" },
    { "g,t", "<cmd>QFixHowm todo<cr>",     desc = "Howm: TODO一覧" },
    { "g,l", "<cmd>QFixHowm list<cr>",     desc = "Howm: メモ一覧" },
    { "g,g", "<cmd>QFixHowm grep<cr>",     desc = "Howm: Grep検索" },
    { "g,q", "<cmd>QFixHowm calendar<cr>", desc = "Howm: カレンダー" },
  },
  opts = {
    howm_dir = "~/howm",
    filename_format = "%Y/%m/%Y-%m-%d-%H%M%S.howm",
    diary_format = "%Y/%m/%Y-%m-%d.howm",
    keymap_prefix = "g,",
    schedule_days = 30,
    use_ripgrep = true,
    ui = {
      mode = "split", -- "split" | "float"
      preview = true,
    },
  },
}
```
