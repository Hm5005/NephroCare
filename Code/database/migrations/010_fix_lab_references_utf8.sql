USE NephroCareSys;
GO

UPDATE ref.LabTestCategories SET CategoryNameAr = N'وظائف الكلى' WHERE CategoryCode = N'KIDNEY_PROFILE';
UPDATE ref.LabTestCategories SET CategoryNameAr = N'الأملاح' WHERE CategoryCode = N'ELECTROLYTES';
UPDATE ref.LabTestCategories SET CategoryNameAr = N'وظائف الكبد' WHERE CategoryCode = N'LIVER_FUNCTION';
UPDATE ref.LabTestCategories SET CategoryNameAr = N'صورة الدم' WHERE CategoryCode = N'CBC';
UPDATE ref.LabTestCategories SET CategoryNameAr = N'العدوى' WHERE CategoryCode = N'INFECTION';
UPDATE ref.LabTestCategories SET CategoryNameAr = N'دراسات الحديد' WHERE CategoryCode = N'IRON_STUDIES';

UPDATE ref.LabTests SET TestNameAr = N'اليوريا' WHERE TestCode = N'BLOOD_UREA';
UPDATE ref.LabTests SET TestNameAr = N'الكرياتينين' WHERE TestCode = N'S_CREATININE';
UPDATE ref.LabTests SET TestNameAr = N'حمض اليوريك' WHERE TestCode = N'URIC_ACID';
UPDATE ref.LabTests SET TestNameAr = N'الصوديوم' WHERE TestCode = N'SODIUM';
UPDATE ref.LabTests SET TestNameAr = N'البوتاسيوم' WHERE TestCode = N'POTASSIUM';
UPDATE ref.LabTests SET TestNameAr = N'الكلوريد' WHERE TestCode = N'CHLORIDE';
UPDATE ref.LabTests SET TestNameAr = N'الكالسيوم' WHERE TestCode = N'CALCIUM';
UPDATE ref.LabTests SET TestNameAr = N'الفوسفور' WHERE TestCode = N'PHOSPHORUS';
UPDATE ref.LabTests SET TestNameAr = N'هرمون جار الدرقية' WHERE TestCode = N'PTH';
UPDATE ref.LabTests SET TestNameAr = N'كريات الدم البيضاء' WHERE TestCode = N'WBC';
UPDATE ref.LabTests SET TestNameAr = N'كريات الدم الحمراء' WHERE TestCode = N'RBC';
UPDATE ref.LabTests SET TestNameAr = N'الهيموجلوبين' WHERE TestCode = N'HB';
UPDATE ref.LabTests SET TestNameAr = N'الهيماتوكريت' WHERE TestCode = N'HEMATOCRIT';
UPDATE ref.LabTests SET TestNameAr = N'الصفائح' WHERE TestCode = N'PLATELETS';
UPDATE ref.LabTests SET TestNameAr = N'البيليروبين' WHERE TestCode = N'BILIRUBIN';
UPDATE ref.LabTests SET TestNameAr = N'حديد الدم' WHERE TestCode = N'S_IRON';

UPDATE ref.SampleTypes SET SampleTypeNameAr = N'دم - مصل', DefaultTubeColorAr = N'أصفر' WHERE SampleTypeCode = N'BLOOD_SERUM';
UPDATE ref.SampleTypes SET SampleTypeNameAr = N'دم - EDTA', DefaultTubeColorAr = N'بنفسجي' WHERE SampleTypeCode = N'BLOOD_EDTA';
UPDATE ref.SampleTypes SET SampleTypeNameAr = N'دم - سترات', DefaultTubeColorAr = N'أزرق' WHERE SampleTypeCode = N'BLOOD_CITRATE';
UPDATE ref.SampleTypes SET SampleTypeNameAr = N'بلازما' WHERE SampleTypeCode = N'PLASMA';
UPDATE ref.SampleTypes SET SampleTypeNameAr = N'بول' WHERE SampleTypeCode = N'URINE';
UPDATE ref.SampleTypes SET SampleTypeNameAr = N'مسحة' WHERE SampleTypeCode = N'SWAB';
UPDATE ref.SampleTypes SET SampleTypeNameAr = N'أخرى' WHERE SampleTypeCode = N'OTHER';
GO
