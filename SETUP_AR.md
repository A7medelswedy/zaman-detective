# 🚀 دليل التشغيل: محقق الزمن (Godot 4) × Claude Code

## 1. تسطيب الحاجات على جهازك (مرة واحدة)
1. **Godot 4.x stable، النسخة العادية (Standard)، مش .NET.** نزّله من godotengine.org.
2. افتح Godot، وروح على **Editor → Manage Export Templates → Download and Install**. من غيرها مش هتعرف تطلّع نسخة ويب أو ديسكتوب.
3. خلّي أمر `godot` يشتغل من الترمينال:
   - **Windows:** حط فولدر Godot في الـ PATH، وسمّي الملف `godot.exe`
   - **Mac:** `ln -s /Applications/Godot.app/Contents/MacOS/Godot /usr/local/bin/godot`
   - **اتأكد:** `godot --version`
4. **Python 3.11** و `pip install gdtoolkit` (ده للـ lint والـ format بتاع GDScript)
5. **Docker**، عشان الباك إند
6. **Blender** (اختياري، للمرحلة النهائية): ده اللي هيحوّل موديلات الـ 3D لـ pixel art

## 2. الريبو
```bash
cd zaman-detective
git init && git add . && git commit -m "Project kit: Godot specs, agents, skills"
gh repo create zaman-detective --private --source=. --push
cp .env.example backend/.env     # وحط الـ API keys جوه
```

## 3. إضافات Claude Code
افتح `claude` جوه فولدر المشروع واكتب:
```
/plugin marketplace add anthropics/skills
/plugin install example-skills@anthropic-agent-skills
/plugin install document-skills@anthropic-agent-skills
```
> لو الأسماء اتغيرت، اكتب `/plugin` واختار من القايمة.

وفي الترمينال العادي:
```bash
claude mcp add playwright -- npx @playwright/mcp@latest                 # بيلعب نسخة الويب ويصوّرها
claude mcp add --transport http context7 https://mcp.context7.com/mcp   # documentation محدّثة لـ Godot 4
```
**اختياري:** في MCP servers بتخلّي Claude يشغّل مشروع Godot ويقرا الأخطاء بتاعته مباشرة. دوّر على "godot mcp" على GitHub، واختار واحد عليه نشاط وبيدعم Godot 4، واقرا الكود بتاعه قبل ما تسطّبه.

**ليه الإضافات دي مهمة:** Claude Code **مبيشوفش شاشة Godot**. عشان كده بيطلّع نسخة ويب، ويفتحها بـ Playwright، ويصوّرها ويشوف إيه اللي باظ. **وانت كمان لازم تبص بعينك** بعد كل مهمة فيها رسومات.

## 4. أول رسالة لـ Claude Code
```
اقرأ CLAUDE.md وdocs/ كلها. بعدين ادخل plan mode واعرض خطتك لـ Phase 0 (T0.1 → T0.4).
أنا جديد على تطوير الألعاب: اشرحلي كل مفهوم جديد في سطر لما تستخدمه.
بعد ما أوافق، نفّذ مهمة مهمة، شغّل الاختبارات، اعمل commit، وعلّم في docs/TASKS.md.
```

**رسايل جاهزة بعد كده:**
- `كمّل أول مهمة مش متعلّم عليها في docs/TASKS.md.`
- `طلّع نسخة ويب، وخلّي الـ game-qa agent يلعبها كاملة (أونلاين، ووقّف الباك إند، والأوفلاين)، وبعدين صلّح الـ P0 والـ P1.`
- `استخدم الـ add-era skill وابني العصر الفاطمي، وخلّي الـ narrative-writer يراجع التاريخ.`
- `استخدم الـ run-evals skill وطلّع التقرير.`
- `استخدم الـ write-proposal skill واملا التمبلت.`

## 5. ازاي تشتغل مع Claude من غير ما توقف
- **شغّل جلستين في نفس الوقت** بـ git worktrees: واحدة للعبة (`game/`)، وواحدة للباك إند والأدوات (`backend/` و `tools/`).
  ```bash
  git worktree add ../zd-game -b game
  git worktree add ../zd-ai   -b ai
  ```
- **مهمة واحدة في كل مرة**، و `/clear` بين المهام الكبيرة.
- **plan mode** (Shift+Tab) لأي مهمة بتلمس أكتر من ملفين.
- **افتح المشروع في Godot بعد كل مهمة فيها رسومات**، واضغط F5 والعب بنفسك.
- لو Claude لفّ حوالين باج أكتر من مرتين، قوله يكتبه في Blockers ويعدّي.
- **حط حد للصرف** على الـ API keys.

## 6. المواعيد
| التاريخ | المطلوب |
|---|---|
| 28 نوفمبر | Phase 0 + تجميع الفريق + المشرف |
| 29 | Phase 1: عصر واحد isometric شغال + أول نسخة ويب |
| 30 | Phase 2: السفر عبر الزمن + بنك الأوفلاين |
| 1 ديسمبر | Phase 3: التقييم + الرسومات + نسخة الديسكتوب |
| **2 ديسمبر الساعة 6 المغرب** | ⛔ Feature freeze |
| **3 ديسمبر** | الفيديو + المقترح، **والتقديم قبل الساعة 3 العصر** |
