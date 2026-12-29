# 工作台侧边栏 l10n（ss-l10n）

新增 21 个三语 key（`lib/l10n/app_en.arb`、`app_zh.arb`、`app_vi.arb`，由 `flutter gen-l10n` 生成 `app_localizations*.dart`）。
未复用已有 key：现有 `workModeName`（工作模式/Làm việc）语义是模式选择器里的模式名，与侧边栏界面切换项「工作 / Work」不同，故新增 `workSurfaceWork`。
代码尚未引用这些 key（ss-sidebar / ss-ppt-sidebar 并行开发中），key 名按任务约定固定，不重命名。

## Key 清单（中 / 英 / 越）

| key | zh | en | vi |
| --- | --- | --- | --- |
| workSurfaceCoding | 编程 | Code | Lập trình |
| workSurfaceWork | 工作 | Work | Làm việc |
| workSurfaceToggleTooltip | 切换编程/工作界面 | Switch between coding and work | Chuyển giữa giao diện lập trình và làm việc |
| pptSidebarTitle | PPT 工作台 | PPT workspace | Bảng làm việc PPT |
| pptSidebarEmpty | 在对话里让模型创建或修改 PPT，或点击下方新建/打开 | Ask the model to create or edit a PPT in the chat, or use New/Open below | Hãy nhờ mô hình tạo hoặc sửa PPT trong cuộc trò chuyện, hoặc nhấn Tạo mới/Mở bên dưới |
| pptSidebarNew | 新建演示文稿 | New presentation | Bài trình chiếu mới |
| pptSidebarOpen | 打开 PPT… | Open PPT… | Mở PPT… |
| pptSidebarClose | 关闭 | Close | Đóng |
| pptSidebarRefresh | 刷新 | Refresh | Làm mới |
| pptSidebarTitleField | 标题 | Title | Tiêu đề |
| pptSidebarBulletsField | 要点（每行一条） | Bullets (one per line) | Ý chính (mỗi dòng một ý) |
| pptSidebarNotesField | 备注 | Notes | Ghi chú |
| pptSidebarAddSlide | 添加页 | Add slide | Thêm trang |
| pptSidebarDeleteSlide | 删除当前页 | Delete slide | Xóa trang hiện tại |
| pptSidebarPage | 第 {n} 页 | Slide {n} | Trang {n} |
| pptSidebarModelEditing | 模型正在编辑第 {n} 页… | The model is editing slide {n}… | Mô hình đang chỉnh sửa trang {n}… |
| pptSidebarSaving | 保存中… | Saving… | Đang lưu… |
| pptSidebarSaved | 已保存并刷新预览 | Saved and preview refreshed | Đã lưu và làm mới bản xem trước |
| pptSidebarHint | 模型直接修改当前 PPT；每次修改自动保存并刷新预览 | The model edits the current PPT directly; every change is saved and previewed here | Mô hình chỉnh sửa trực tiếp PPT hiện tại; mỗi thay đổi được tự động lưu và làm mới bản xem trước |
| pptSidebarOpenFailed | 无法打开演示文稿：{error} | Could not open the presentation: {error} | Không thể mở bản trình chiếu: {error} |
| pptSidebarSaveFailed | 保存失败：{error} | Save failed: {error} | Lưu thất bại: {error} |

占位符（在 app_en.arb 中声明）：`n`（int）、`error`（String）。生成 getter：
`String pptSidebarPage(int n)`、`String pptSidebarModelEditing(int n)`、`String pptSidebarOpenFailed(String error)`、`String pptSidebarSaveFailed(String error)`。

## 验证

- `flutter gen-l10n`：退出码 0；三个 `app_localizations_*.dart` 均含 21 个新 getter。
- `flutter analyze lib/l10n`：仅 1 条既有 info（`app_localizations.dart:90` GlobalMaterialLocalizations 废弃提示），0 error。
- `flutter test test/l10n test/l10n_test.dart`：26 通过 / 0 失败（首次加载因其他代理并发编辑的 `lib/workmode/ui/ppt_sidebar_parts.dart` 编译错误失败，重试后通过；与本改动无关）。
