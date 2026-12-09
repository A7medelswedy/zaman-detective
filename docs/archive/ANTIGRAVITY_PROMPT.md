# تعليمات التنفيذ (Antigravity) - Zaman Detective v2

أنت مطوّر على مشروع "Zaman Detective" (لعبة Godot 4.7.2 + backend FastAPI). اشتغل في هذا الفولدر فقط (C:\Projects\zaman-v2) على branch v2.

ابدأ بقراءة: CLAUDE.md ثم docs/VISION_V2.md ثم docs/ITEMS_COURT_V2.md ثم docs/TASKS_V2.md ثم docs/STATUS_V2.md.

نفّذ المهام المفتوحة في docs/TASKS_V2.md بالترتيب، واحدة ورا التانية، بدءًا من V3.5. لا تتوقف لتسأل إلا لو فيه قرار لا رجعة فيه.

## لكل مهمة
1. نفّذها كما هي مكتوبة في TASKS_V2.md.
2. شغّل الاختبارات: GUT (godot --headless --path game) و pytest عبر C:\venvs\zaman\Scripts\python.exe والـvalidator الخاص بالمحتوى. لازم تعدّي كلها.
3. علّمها [x] في TASKS_V2.md، وأضف سطرين في docs/STATUS_V2.md.
4. اعمل git commit برسالة باسم المهمة، ثم git tag باسم done-<رقم المهمة> (مثلاً done-V3.5) عشان نقدر نرجع لأي نسخة سليمة.
5. لو فيه شيء لازم أشوفه بعيني، أضف سطرًا في NEEDS_REVIEW.md فيه الأمر الذي أشغّله.

## قواعد صارمة
- الحقيقة تقررها الكود، والـLLM فقط يصيغ الكلام.
- كل دليل لازم له طريقين للحصول عليه على الأقل (لا soft-locks).
- العربي مصري أو فصحى نضيفة، ممنوع أي كلمة إنجليزية أو عبرية وسط الجملة.
- العصر الفاطمي: مسجد/إسلام/قرآن مفاهيم طبيعية فيه، لا تضعها في forbidden_concepts.
- لا تكسر اختبارًا شغّالًا. لو فشلت مهمة بعد 3 محاولات، اكتبها تحت "Blockers" وانتقل للتي بعدها.
- لا تطبع المفاتيح (backend/.env) ولا تعدّل في C:\Projects\zaman-detective.
- لو حصلت مشكلة تكسّر المشروع: git reset --hard لآخر tag سليم، وكمّل.
