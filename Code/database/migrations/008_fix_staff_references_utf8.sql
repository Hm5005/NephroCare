USE NephroCareSys;
GO

UPDATE ref.StaffCategories SET CategoryNameAr = N'طبيب' WHERE CategoryCode = N'DOCTOR';
UPDATE ref.StaffCategories SET CategoryNameAr = N'ممرض' WHERE CategoryCode = N'NURSE';
UPDATE ref.StaffCategories SET CategoryNameAr = N'مسعف' WHERE CategoryCode = N'PARAMEDIC';
UPDATE ref.StaffCategories SET CategoryNameAr = N'إداري' WHERE CategoryCode = N'ADMINISTRATIVE';
UPDATE ref.StaffCategories SET CategoryNameAr = N'فني تحاليل' WHERE CategoryCode = N'LAB_TECHNICIAN';
UPDATE ref.StaffCategories SET CategoryNameAr = N'فني أشعة' WHERE CategoryCode = N'RADIOLOGY_TECHNICIAN';
UPDATE ref.StaffCategories SET CategoryNameAr = N'مسؤول مخزن' WHERE CategoryCode = N'STORE_MANAGER';
UPDATE ref.StaffCategories SET CategoryNameAr = N'استعلامات' WHERE CategoryCode = N'RECEPTION';
UPDATE ref.StaffCategories SET CategoryNameAr = N'أخرى' WHERE CategoryCode = N'OTHER';

UPDATE ref.ContractTypes SET ContractNameAr = N'تعيين' WHERE ContractCode = N'APPOINTMENT';
UPDATE ref.ContractTypes SET ContractNameAr = N'عقد' WHERE ContractCode = N'CONTRACT';
UPDATE ref.ContractTypes SET ContractNameAr = N'متعاون' WHERE ContractCode = N'COLLABORATOR';
UPDATE ref.ContractTypes SET ContractNameAr = N'مؤقت' WHERE ContractCode = N'TEMPORARY';
UPDATE ref.ContractTypes SET ContractNameAr = N'أخرى' WHERE ContractCode = N'OTHER';

UPDATE ref.SalaryTypes SET SalaryNameAr = N'مرتب ثابت' WHERE SalaryCode = N'FIXED';
UPDATE ref.SalaryTypes SET SalaryNameAr = N'بنظام الساعات' WHERE SalaryCode = N'HOURLY';
UPDATE ref.SalaryTypes SET SalaryNameAr = N'حسب الورديات' WHERE SalaryCode = N'SHIFT_BASED';
UPDATE ref.SalaryTypes SET SalaryNameAr = N'أخرى' WHERE SalaryCode = N'OTHER';
GO
