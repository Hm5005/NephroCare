/*
  036 - Repair Arabic reference texts stored with a broken encoding.

  Some reference rows (units, statuses, genders, marital statuses, document types, specialties, alert
  severities and rules, three permission names...) were inserted from a UTF-8 file read as Windows-1256,
  so the screens showed text like "ظ…ظ„ط¬ظ…" instead of "ملجم". Each statement below replaces one exact
  broken value with its correct Arabic text (the broken bytes decoded as UTF-8). A row that is already
  correct does not match and is left alone, so the script is safe to run more than once.

  Run with sqlcmd -f 65001 (UTF-8), like every migration.
*/
SET NOCOUNT ON;
GO
UPDATE [ref].[MedicationBagStatuses] SET [StatusNameAr] = N'تم تجهيزها' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'طھظ… طھط¬ظ‡ظٹط²ظ‡ط§' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicationBagStatuses] SET [StatusNameAr] = N'معتمدة من الطبيب' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط¹طھظ…ط¯ط© ظ…ظ† ط§ظ„ط·ط¨ظٹط¨' COLLATE Latin1_General_BIN;
UPDATE [ref].[Genders] SET [GenderNameAr] = N'أنثى' WHERE [GenderNameAr] COLLATE Latin1_General_BIN = N'ط£ظ†ط«ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[MaritalStatuses] SET [StatusNameAr] = N'أرمل' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ط£ط±ظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[MaritalStatuses] SET [StatusNameAr] = N'مطلق' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط·ظ„ظ‚' COLLATE Latin1_General_BIN;
UPDATE [ref].[MaritalStatuses] SET [StatusNameAr] = N'متزوج' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…طھط²ظˆط¬' COLLATE Latin1_General_BIN;
UPDATE [sec].[Permissions] SET [PermissionNameAr] = N'إدارة الجرد والتسويات' WHERE [PermissionNameAr] COLLATE Latin1_General_BIN = N'ط¥ط¯ط§ط±ط© ط§ظ„ط¬ط±ط¯ ظˆط§ظ„طھط³ظˆظٹط§طھ' COLLATE Latin1_General_BIN;
UPDATE [sec].[Permissions] SET [PermissionNameAr] = N'تسجيل قراءات التمريض أثناء الجلسة' WHERE [PermissionNameAr] COLLATE Latin1_General_BIN = N'طھط³ط¬ظٹظ„ ظ‚ط±ط§ط،ط§طھ ط§ظ„طھظ…ط±ظٹط¶ ط£ط«ظ†ط§ط، ط§ظ„ط¬ظ„ط³ط©' COLLATE Latin1_General_BIN;
UPDATE [sec].[Permissions] SET [PermissionNameAr] = N'تقارير المخزون والتكاليف' WHERE [PermissionNameAr] COLLATE Latin1_General_BIN = N'طھظ‚ط§ط±ظٹط± ط§ظ„ظ…ط®ط²ظˆظ† ظˆط§ظ„طھظƒط§ظ„ظٹظپ' COLLATE Latin1_General_BIN;
UPDATE [sec].[Permissions] SET [DescriptionAr] = N'إنشاء واعتماد الجرد والتسويات المخزنية.' WHERE [DescriptionAr] COLLATE Latin1_General_BIN = N'ط¥ظ†ط´ط§ط، ظˆط§ط¹طھظ…ط§ط¯ ط§ظ„ط¬ط±ط¯ ظˆط§ظ„طھط³ظˆظٹط§طھ ط§ظ„ظ…ط®ط²ظ†ظٹط©.' COLLATE Latin1_General_BIN;
UPDATE [sec].[Permissions] SET [DescriptionAr] = N'تقارير استهلاك المرضى والجلسات والأطباء والأجهزة.' WHERE [DescriptionAr] COLLATE Latin1_General_BIN = N'طھظ‚ط§ط±ظٹط± ط§ط³طھظ‡ظ„ط§ظƒ ط§ظ„ظ…ط±ط¶ظ‰ ظˆط§ظ„ط¬ظ„ط³ط§طھ ظˆط§ظ„ط£ط·ط¨ط§ط، ظˆط§ظ„ط£ط¬ظ‡ط²ط©.' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'استلمها المعمل' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ط§ط³طھظ„ظ…ظ‡ط§ ط§ظ„ظ…ط¹ظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'تم أخذ العينة' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'طھظ… ط£ط®ط° ط§ظ„ط¹ظٹظ†ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'تم إدخال النتائج' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'طھظ… ط¥ط¯ط®ط§ظ„ ط§ظ„ظ†طھط§ط¦ط¬' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'مرسلة للمعمل' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط±ط³ظ„ط© ظ„ظ„ظ…ط¹ظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'مرفوضة' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط±ظپظˆط¶ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'مطلوبة' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط·ظ„ظˆط¨ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[LabSampleStatuses] SET [StatusNameAr] = N'ملغاة' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„ط؛ط§ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'أخرى' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'ط£ط®ط±ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'إثبات هوية' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'ط¥ط«ط¨ط§طھ ظ‡ظˆظٹط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'تحويل طبي' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'طھط­ظˆظٹظ„ ط·ط¨ظٹ' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'تقرير أشعة' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'طھظ‚ط±ظٹط± ط£ط´ط¹ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'تقرير طبي' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'طھظ‚ط±ظٹط± ط·ط¨ظٹ' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'تقرير معمل' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'طھظ‚ط±ظٹط± ظ…ط¹ظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[DocumentTypes] SET [DocumentTypeNameAr] = N'موافقة قانونية' WHERE [DocumentTypeNameAr] COLLATE Latin1_General_BIN = N'ظ…ظˆط§ظپظ‚ط© ظ‚ط§ظ†ظˆظ†ظٹط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'جرام' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ط¬ط±ط§ظ…' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'جرام/ديسيلتر' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ط¬ط±ط§ظ…/ط¯ظٹط³ظٹظ„طھط±' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'وحدة دولية' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظˆط­ط¯ط© ط¯ظˆظ„ظٹط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'قرص' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ‚ط±طµ' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'قطعة' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ‚ط·ط¹ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'لتر' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ„طھط±' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'مل' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'ملجم' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„ط¬ظ…' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'ملجم/ديسيلتر' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„ط¬ظ…/ط¯ظٹط³ظٹظ„طھط±' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'مليمول/لتر' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„ظٹظ…ظˆظ„/ظ„طھط±' COLLATE Latin1_General_BIN;
UPDATE [ref].[UnitsOfMeasure] SET [UnitNameAr] = N'فيال' WHERE [UnitNameAr] COLLATE Latin1_General_BIN = N'ظپظٹط§ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'باطنة' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط¨ط§ط·ظ†ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'أخرى' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط£ط®ط±ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'أمراض الكلى' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط£ظ…ط±ط§ط¶ ط§ظ„ظƒظ„ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'أمراض معدية' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط£ظ…ط±ط§ط¶ ظ…ط¹ط¯ظٹط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'الغسيل الكلوي' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط§ظ„ط؛ط³ظٹظ„ ط§ظ„ظƒظ„ظˆظٹ' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'طب المختبرات' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط·ط¨ ط§ظ„ظ…ط®طھط¨ط±ط§طھ' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'قلب' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ظ‚ظ„ط¨' COLLATE Latin1_General_BIN;
UPDATE [ref].[ReferralStatuses] SET [StatusNameAr] = N'مرسل' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط±ط³ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[ReferralStatuses] SET [StatusNameAr] = N'مرفوض' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط±ظپظˆط¶' COLLATE Latin1_General_BIN;
UPDATE [ref].[ReferralStatuses] SET [StatusNameAr] = N'مسودة' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط³ظˆط¯ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[ReferralStatuses] SET [StatusNameAr] = N'مقبول' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ‚ط¨ظˆظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[ReferralStatuses] SET [StatusNameAr] = N'ملغى' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„ط؛ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[ReferralStatuses] SET [StatusNameAr] = N'مكتمل' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ظƒطھظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[AlertSeverities] SET [SeverityNameAr] = N'طارئ' WHERE [SeverityNameAr] COLLATE Latin1_General_BIN = N'ط·ط§ط±ط¦' COLLATE Latin1_General_BIN;
UPDATE [ref].[AlertSeverities] SET [SeverityNameAr] = N'حرج' WHERE [SeverityNameAr] COLLATE Latin1_General_BIN = N'ط­ط±ط¬' COLLATE Latin1_General_BIN;
UPDATE [ref].[AlertSeverities] SET [SeverityNameAr] = N'تنبيه' WHERE [SeverityNameAr] COLLATE Latin1_General_BIN = N'طھظ†ط¨ظٹظ‡' COLLATE Latin1_General_BIN;
UPDATE [ref].[AlertSeverities] SET [SeverityNameAr] = N'معلومة' WHERE [SeverityNameAr] COLLATE Latin1_General_BIN = N'ظ…ط¹ظ„ظˆظ…ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderTypes] SET [OrderTypeNameAr] = N'دواء أثناء الجلسة' WHERE [OrderTypeNameAr] COLLATE Latin1_General_BIN = N'ط¯ظˆط§ط، ط£ط«ظ†ط§ط، ط§ظ„ط¬ظ„ط³ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderTypes] SET [OrderTypeNameAr] = N'أخرى' WHERE [OrderTypeNameAr] COLLATE Latin1_General_BIN = N'ط£ط®ط±ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderTypes] SET [OrderTypeNameAr] = N'إجراء طبي' WHERE [OrderTypeNameAr] COLLATE Latin1_General_BIN = N'ط¥ط¬ط±ط§ط، ط·ط¨ظٹ' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderTypes] SET [OrderTypeNameAr] = N'تحاليل' WHERE [OrderTypeNameAr] COLLATE Latin1_General_BIN = N'طھط­ط§ظ„ظٹظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderStatuses] SET [StatusNameAr] = N'قيد التنفيذ' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ‚ظٹط¯ ط§ظ„طھظ†ظپظٹط°' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderStatuses] SET [StatusNameAr] = N'مرفوض' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط±ظپظˆط¶' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderStatuses] SET [StatusNameAr] = N'مطلوب' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ط·ظ„ظˆط¨' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderStatuses] SET [StatusNameAr] = N'ملغى' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ظ„ط؛ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderStatuses] SET [StatusNameAr] = N'مكتمل' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ظ…ظƒطھظ…ظ„' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamCategories] SET [CategoryNameAr] = N'أخرى' WHERE [CategoryNameAr] COLLATE Latin1_General_BIN = N'ط£ط®ط±ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamCategories] SET [CategoryNameAr] = N'الأشعة السينية' WHERE [CategoryNameAr] COLLATE Latin1_General_BIN = N'ط§ظ„ط£ط´ط¹ط© ط§ظ„ط³ظٹظ†ظٹط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamCategories] SET [CategoryNameAr] = N'الإيكو' WHERE [CategoryNameAr] COLLATE Latin1_General_BIN = N'ط§ظ„ط¥ظٹظƒظˆ' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamCategories] SET [CategoryNameAr] = N'الموجات فوق الصوتية' WHERE [CategoryNameAr] COLLATE Latin1_General_BIN = N'ط§ظ„ظ…ظˆط¬ط§طھ ظپظˆظ‚ ط§ظ„طµظˆطھظٹط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamCategories] SET [CategoryNameAr] = N'تخطيط القلب' WHERE [CategoryNameAr] COLLATE Latin1_General_BIN = N'طھط®ط·ظٹط· ط§ظ„ظ‚ظ„ط¨' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamTypes] SET [ExamNameAr] = N'أشعة بطن' WHERE [ExamNameAr] COLLATE Latin1_General_BIN = N'ط£ط´ط¹ط© ط¨ط·ظ†' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamTypes] SET [ExamNameAr] = N'إيكو القلب' WHERE [ExamNameAr] COLLATE Latin1_General_BIN = N'ط¥ظٹظƒظˆ ط§ظ„ظ‚ظ„ط¨' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamTypes] SET [ExamNameAr] = N'سونار بطن' WHERE [ExamNameAr] COLLATE Latin1_General_BIN = N'ط³ظˆظ†ط§ط± ط¨ط·ظ†' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamTypes] SET [ExamNameAr] = N'سونار كلى' WHERE [ExamNameAr] COLLATE Latin1_General_BIN = N'ط³ظˆظ†ط§ط± ظƒظ„ظ‰' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamTypes] SET [ExamNameAr] = N'تخطيط قلب' WHERE [ExamNameAr] COLLATE Latin1_General_BIN = N'طھط®ط·ظٹط· ظ‚ظ„ط¨' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [RuleNameAr] = N'ارتفاع البوتاسيوم' WHERE [RuleNameAr] COLLATE Latin1_General_BIN = N'ط§ط±طھظپط§ط¹ ط§ظ„ط¨ظˆطھط§ط³ظٹظˆظ…' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [RuleNameAr] = N'انخفاض الأكسجين أثناء الجلسة' WHERE [RuleNameAr] COLLATE Latin1_General_BIN = N'ط§ظ†ط®ظپط§ط¶ ط§ظ„ط£ظƒط³ط¬ظٹظ† ط£ط«ظ†ط§ط، ط§ظ„ط¬ظ„ط³ط©' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [RuleNameAr] = N'انخفاض الضغط أثناء الجلسة' WHERE [RuleNameAr] COLLATE Latin1_General_BIN = N'ط§ظ†ط®ظپط§ط¶ ط§ظ„ط¶ط؛ط· ط£ط«ظ†ط§ط، ط§ظ„ط¬ظ„ط³ط©' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [RuleNameAr] = N'تعارض عدوى مع جهاز' WHERE [RuleNameAr] COLLATE Latin1_General_BIN = N'طھط¹ط§ط±ط¶ ط¹ط¯ظˆظ‰ ظ…ط¹ ط¬ظ‡ط§ط²' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [RuleNameAr] = N'نقص مخزون' WHERE [RuleNameAr] COLLATE Latin1_General_BIN = N'ظ†ظ‚طµ ظ…ط®ط²ظˆظ†' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [MessageTemplateAr] = N'الصنف وصل إلى الحد الأدنى للمخزون.' WHERE [MessageTemplateAr] COLLATE Latin1_General_BIN = N'ط§ظ„طµظ†ظپ ظˆطµظ„ ط¥ظ„ظ‰ ط§ظ„ط­ط¯ ط§ظ„ط£ط¯ظ†ظ‰ ظ„ظ„ظ…ط®ط²ظˆظ†.' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [MessageTemplateAr] = N'انخفاض ضغط الدم أثناء جلسة الغسيل.' WHERE [MessageTemplateAr] COLLATE Latin1_General_BIN = N'ط§ظ†ط®ظپط§ط¶ ط¶ط؛ط· ط§ظ„ط¯ظ… ط£ط«ظ†ط§ط، ط¬ظ„ط³ط© ط§ظ„ط؛ط³ظٹظ„.' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [MessageTemplateAr] = N'انخفاض تشبع الأكسجين للمريض أثناء جلسة الغسيل.' WHERE [MessageTemplateAr] COLLATE Latin1_General_BIN = N'ط§ظ†ط®ظپط§ط¶ طھط´ط¨ط¹ ط§ظ„ط£ظƒط³ط¬ظٹظ† ظ„ظ„ظ…ط±ظٹط¶ ط£ط«ظ†ط§ط، ط¬ظ„ط³ط© ط§ظ„ط؛ط³ظٹظ„.' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [MessageTemplateAr] = N'قيمة البوتاسيوم حرجة وتحتاج مراجعة طبية.' WHERE [MessageTemplateAr] COLLATE Latin1_General_BIN = N'ظ‚ظٹظ…ط© ط§ظ„ط¨ظˆطھط§ط³ظٹظˆظ… ط­ط±ط¬ط© ظˆطھط­طھط§ط¬ ظ…ط±ط§ط¬ط¹ط© ط·ط¨ظٹط©.' COLLATE Latin1_General_BIN;
UPDATE [alert].[AlertRules] SET [MessageTemplateAr] = N'يوجد تعارض بين حالة العدوى والجهاز/الغرفة المحددة.' WHERE [MessageTemplateAr] COLLATE Latin1_General_BIN = N'ظٹظˆط¬ط¯ طھط¹ط§ط±ط¶ ط¨ظٹظ† ط­ط§ظ„ط© ط§ظ„ط¹ط¯ظˆظ‰ ظˆط§ظ„ط¬ظ‡ط§ط²/ط§ظ„ط؛ط±ظپط© ط§ظ„ظ…ط­ط¯ط¯ط©.' COLLATE Latin1_General_BIN;
-- Values whose mis-decoded form has no typical marker characters (found by a cp1256 round-trip check).
UPDATE [ref].[Genders] SET [GenderNameAr] = N'ذكر' WHERE [GenderNameAr] COLLATE Latin1_General_BIN = N'ط°ظƒط±' COLLATE Latin1_General_BIN;
UPDATE [ref].[MaritalStatuses] SET [StatusNameAr] = N'أعزب' WHERE [StatusNameAr] COLLATE Latin1_General_BIN = N'ط£ط¹ط²ط¨' COLLATE Latin1_General_BIN;
UPDATE [ref].[MedicalSpecialties] SET [SpecialtyNameAr] = N'أشعة' WHERE [SpecialtyNameAr] COLLATE Latin1_General_BIN = N'ط£ط´ط¹ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[SessionOrderTypes] SET [OrderTypeNameAr] = N'أشعة' WHERE [OrderTypeNameAr] COLLATE Latin1_General_BIN = N'ط£ط´ط¹ط©' COLLATE Latin1_General_BIN;
UPDATE [ref].[RadiologyExamTypes] SET [ExamNameAr] = N'أشعة صدر' WHERE [ExamNameAr] COLLATE Latin1_General_BIN = N'ط£ط´ط¹ط© طµط¯ط±' COLLATE Latin1_General_BIN;
GO
