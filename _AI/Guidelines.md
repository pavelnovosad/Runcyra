# 📜 AI Agent Guidelines & Coding Best Practices

This document outlines the requirements and conventions any AI agent must follow when editing this codebase.

## 🏕️ Leave the Campground Cleaner
1. **No Untracked Changes:** Always document new features or completed tasks in the backlog or active tasks.
2. **Clean Up After Yourself:** Do not leave commented-out code blocks, unresolved TODO placeholders, or unused imports.
3. **Preserve Integrity:** Keep all existing comments, documentation, and logic intact unless explicitly asked to modify them.

## ⚙️ Coding Standards
- **Flutter / Dart:**
  - Avoid deprecated APIs (e.g. use `withValues(alpha: x)` instead of `withOpacity(x)`).
  - Make widgets responsive; handle narrow/wide layouts safely to prevent overflow.
  - Follow the structured separation of concerns: Models -> Services -> Screens/Widgets.
- **Unity C#:**
  - Keep save-game compatibility intact when altering `WorldGameState`.
  - Clamp and validate all stats (e.g. `strength`) in `Normalize` and `Validate` routines to prevent corrupted saves.
  - Respect mobile performance requirements (target 30 FPS active, 12 FPS idle/background) to manage thermal throttling.
