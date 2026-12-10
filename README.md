# ASCII Quarium

Windows 主控台裡的 32 位元 MASM 魚缸。可以餵魚、用滑鼠釣魚，也可以拖動傳統主控台視窗，觀察魚和飼料隨水流移動。

## 建置與執行

在專案根目錄執行 `.\build.bat` 會組譯五個模組、連結並啟動 `Aquarium.exe`。只要建置時，執行 `.\build.bat /build` 或原有的 `.\build.cmd`。原執行檔名稱 `AsciiQuarium.exe` 也可以使用。

腳本預設從上一層目錄讀取課程的 `ML.EXE`、`Irvine32.inc`、其相依標頭及 `Irvine32.lib`、`Kernel32.Lib`、`User32.Lib`。若課程檔案裝在其他地方，可在 PowerShell 指定路徑後建置。

```powershell
$env:IRVINE_HOME = 'C:\Irvine'
.\build.bat
```

物件檔放在 `build\`。腳本優先使用課程的組譯器。有安裝 Visual Studio C++ 工具時，會使用其 x86 連結器，也可在課程資料夾缺少組譯器時使用 Visual Studio 的 x86 MASM。

## 操作

| 動作 | 操作方式 |
| --- | --- |
| 瞄準 | 移動滑鼠或按左右方向鍵。水面的 `v` 表示下鉤位置。 |
| 餵魚 | 在水中按滑鼠右鍵，或按 `F` 在瞄準處投餌。魚吃到下沉的 `*` 後，`Fed` 加一。 |
| 拋竿 | 在水中按滑鼠左鍵或按 `R`。看到 `BITE!` 時，按 `R` 或左鍵點擊水中或下方提示列，完成第一次拉竿。 |
| 拉竿角力 | 看到 `PULL!` 時按一下左鍵或 `R`。`SLACK` 期間可以等下一次提示，也可以先按一下，系統會在下一個時機自動拉一次。進度填滿三格後自動收線，魚到達水面時 `Caught` 加一。過久未完成角力，魚會脫鉤。 |
| 收空鉤 | 魚咬鉤前再按左鍵或 `R`。 |
| 暫停／離開 | 空白鍵暫停或繼續。`Q` 或 `Esc` 離開並還原主控台。 |

調整視窗大小時，缸壁、缸底、魚鉤和游動範圍會依可見列欄數更新。小於 56 欄 × 18 列時會顯示提示並暫停模擬，放大後可接續遊玩。要體驗視窗搖晃，可用 `conhost.exe .\Aquarium.exe` 啟動傳統 Windows 主控台後快速拖動標題列。Windows Terminal 的虛擬主控台通常無法回報外層視窗的桌面位移。

## 模組分工與 PR

組員 A 負責繪圖，B 負責滑鼠釣魚，C 負責視窗物理。三條遠端分支共用同一份可執行的魚缸。接受協作者邀請後，第一次下載專案的組員 A 可執行以下指令。

```powershell
git clone https://github.com/tsaimatthew2022-oss/ASCII-Aquarium-ASM.git
cd ASCII-Aquarium-ASM
git switch --track origin/feat/render-engine
```

組員 B 將最後一行改為 `git switch --track origin/feat/fishing-mouse`，組員 C 使用 `git switch --track origin/feat/window-physics`。已有本機分支的組員可直接執行 `git switch 分支名稱`。修改並提交後執行 `git push`，從自己的分支向 `main` 開 Pull Request。

| 路徑 | 負責內容 | 分支用途 |
| --- | --- | --- |
| `include/aquarium.inc` | 共用常數、結構、程序原型與跨模組資料宣告 | 共用介面隨相關功能一起審查 |
| `src/main.asm` | 進入點、主控台設定、遊戲迴圈、離開時還原 | 修改主迴圈時可另開 `feat/game-loop` |
| `src/render.asm` | A 負責畫面緩衝區、水波、水草、海床與狀態列的整幀繪製 | `feat/render-engine` |
| `src/fish_ai.asm` | 魚群、邊界反彈、索餌、飼料生命週期與水流位移 | 修改魚群邏輯時可另開 `feat/fish-ai` |
| `src/fishing.asm` | B 負責滑鼠與鍵盤事件、魚線繪製、咬鉤、角力與收線計分 | `feat/fishing-mouse` |
| `src/win_physics.asm` | C 負責可見視窗座標、尺寸與桌面位移偵測，更新缸壁與水流 | `feat/window-physics` |

以能組譯執行的版本作為 `main` 基準。組員從同一基準開功能分支，每個 PR 說明負責的模組、操作方式和測試結果。共用資料由一個模組定義，其他模組透過標頭中的 `EXTERNDEF` 存取。跨模組程序變更時，一併更新 `PROTO` 和呼叫端。只有 `main.asm` 使用 `END main`。

合併前可執行 `.\build.bat`，測試投餌計分、完成一次角力、主動收空鉤、縮放時的魚缸邊界，以及離開後是否回到原本畫面。
