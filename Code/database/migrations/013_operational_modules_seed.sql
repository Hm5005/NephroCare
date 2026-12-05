/*
  NephroCareSys Migration 013
  Seed operational reference data required by inventory/pharmacy/EMR screens.
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF NOT EXISTS (SELECT 1 FROM ref.InventoryItemCategories WHERE CategoryCode = N'MEDICATION')
    INSERT INTO ref.InventoryItemCategories (CategoryCode, CategoryNameAr, CategoryNameEn, IsMedication, IsDialysisConsumable, IsActive)
    VALUES (N'MEDICATION', N'أدوية', N'Medication', 1, 0, 1);

IF NOT EXISTS (SELECT 1 FROM ref.InventoryItemCategories WHERE CategoryCode = N'DIALYSIS_CONSUMABLE')
    INSERT INTO ref.InventoryItemCategories (CategoryCode, CategoryNameAr, CategoryNameEn, IsMedication, IsDialysisConsumable, IsActive)
    VALUES (N'DIALYSIS_CONSUMABLE', N'مستهلكات الغسيل', N'Dialysis consumable', 0, 1, 1);

IF NOT EXISTS (SELECT 1 FROM ref.InventoryItemCategories WHERE CategoryCode = N'LAB_SUPPLY')
    INSERT INTO ref.InventoryItemCategories (CategoryCode, CategoryNameAr, CategoryNameEn, IsMedication, IsDialysisConsumable, IsActive)
    VALUES (N'LAB_SUPPLY', N'مستلزمات المختبر', N'Lab supply', 0, 0, 1);
GO

IF NOT EXISTS (SELECT 1 FROM inventory.InventoryLocations WHERE LocationCode = N'MAIN_PHARMACY')
    INSERT INTO inventory.InventoryLocations (LocationCode, LocationNameAr, DepartmentID, IsPharmacy, IsActive)
    VALUES (N'MAIN_PHARMACY', N'الصيدلية الرئيسية', NULL, 1, 1);

IF NOT EXISTS (SELECT 1 FROM inventory.InventoryLocations WHERE LocationCode = N'DIALYSIS_STORE')
    INSERT INTO inventory.InventoryLocations (LocationCode, LocationNameAr, DepartmentID, IsPharmacy, IsActive)
    VALUES (N'DIALYSIS_STORE', N'مخزن الغسيل الكلوي', NULL, 0, 1);
GO

IF NOT EXISTS (SELECT 1 FROM inventory.Suppliers WHERE SupplierCode = N'DEFAULT')
    INSERT INTO inventory.Suppliers (SupplierCode, SupplierNameAr, SupplierNameEn, IsActive)
    VALUES (N'DEFAULT', N'مورد عام', N'Default supplier', 1);
GO

IF NOT EXISTS (SELECT 1 FROM pharmacy.Medications WHERE MedicationCode = N'HEPARIN')
    INSERT INTO pharmacy.Medications (MedicationCode, MedicationNameAr, MedicationNameEn, GenericName, DefaultUnitID, IsHighAlert, IsDialysisMedication, IsActive)
    VALUES (N'HEPARIN', N'هيبارين', N'Heparin', N'Heparin', 5, 1, 1, 1);

IF NOT EXISTS (SELECT 1 FROM pharmacy.Medications WHERE MedicationCode = N'EPO')
    INSERT INTO pharmacy.Medications (MedicationCode, MedicationNameAr, MedicationNameEn, GenericName, DefaultUnitID, IsHighAlert, IsDialysisMedication, IsActive)
    VALUES (N'EPO', N'إريثروبويتين', N'Erythropoietin', N'Erythropoietin', 5, 0, 1, 1);

IF NOT EXISTS (SELECT 1 FROM pharmacy.Medications WHERE MedicationCode = N'IRON')
    INSERT INTO pharmacy.Medications (MedicationCode, MedicationNameAr, MedicationNameEn, GenericName, DefaultUnitID, IsHighAlert, IsDialysisMedication, IsActive)
    VALUES (N'IRON', N'حديد', N'Iron', N'Iron', 1, 0, 1, 1);
GO

PRINT N'Migration 013 completed: operational reference data seeded.';
GO
