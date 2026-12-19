@IsTest
private class ObjectHierarchyControllerTest {

    // 1. TEST DATA

    @TestSetup
    static void createTestData() {

        // Create Object A
        Object_A__c objectA = new Object_A__c();
        setName(objectA, 'Project A');
        insert objectA;

        String newStatus = getStatusValue('New');
        String completedStatus = getStatusValue('Completed');

        // Create Object B records
        Object_B__c b1 = new Object_B__c(
            Object_A__c = objectA.Id,
            Status__c = newStatus
        );
        setName(b1, 'B Alpha');

        Object_B__c b2 = new Object_B__c(
            Object_A__c = objectA.Id,
            Status__c = completedStatus
        );
        setName(b2, 'B Charlie');

        insert new List<Object_B__c>{ b1, b2 };

        // Create Object C records
        Object_C__c c1 = new Object_C__c(
            Object_B__c = b1.Id,
            Status__c = newStatus
        );
        setName(c1, 'C Bravo');

        Object_C__c c2 = new Object_C__c(
            Object_B__c = b2.Id,
            Status__c = completedStatus
        );
        setName(c2, 'C Delta');

        insert new List<Object_C__c>{ c1, c2 };
    }

    // 2. HELPER METHODS

	private static void setName(SObject record, String value) {
    	Schema.DescribeFieldResult nameDescribe =
       		record.getSObjectType().getDescribe().fields.getMap().get('Name').getDescribe();

    	if (nameDescribe.isCreateable() &&
        	!nameDescribe.isAutoNumber()) {
        	record.put('Name', value);
    	}
	}

    private static String getStatusValue(String desiredValue) {

        Schema.DescribeFieldResult fieldDescribe =
            Object_B__c.Status__c.getDescribe();

        if (fieldDescribe.getType() != Schema.DisplayType.Picklist) {
            return desiredValue;
        }

        for (
            Schema.PicklistEntry entry :
            fieldDescribe.getPicklistValues()
        ) {
            if (entry.isActive() && entry.getValue() == desiredValue) {
                return desiredValue;
            }
        }

        for (
            Schema.PicklistEntry entry :
            fieldDescribe.getPicklistValues()
        ) {
            if (entry.isActive()) {
                return entry.getValue();
            }
        }

        return desiredValue;
    }


    private static Id getObjectAId() {

        return [
            SELECT Id
            FROM Object_A__c
            LIMIT 1
        ].Id;
    }


    // 3. TEST: GET ALL HIERARCHY RECORDS

    @IsTest
    static void testGetHierarchyRecords() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse response =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'ASC',
                null,
                50
            );

        Test.stopTest();

        System.assertEquals(4, response.records.size());
        System.assertEquals(false, response.hasMoreRecords);
        System.assertEquals(null, response.nextCursor);

        Integer countB = 0;
        Integer countC = 0;

        for (
            ObjectHierarchyController.HierarchyRecord record :
            response.records
        ) {

            if (record.recordType == 'Object B') {
                countB++;
                System.assertNotEquals(null, record.parentName);
            }

            if (record.recordType == 'Object C') {
                countC++;
                System.assertNotEquals(null, record.parentName);
            }
        }

        System.assertEquals(2, countB);
        System.assertEquals(2, countC);
    }


    // 4. TEST: STATUS FILTER

    @IsTest
    static void testStatusFilter() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse response =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'New',
                'Name',
                'ASC',
                null,
                50
            );

        Test.stopTest();

        System.assertEquals(2, response.records.size());

        for (
            ObjectHierarchyController.HierarchyRecord record :
            response.records
        ) {
            System.assertEquals('New', record.status);
        }
    }

    // 5. TEST: NAME SORTING ASCENDING

    @IsTest
    static void testNameSortingAscending() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse response =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'ASC',
                null,
                50
            );

        Test.stopTest();

        System.assertEquals('B Alpha', response.records[0].name);
        System.assertEquals('C Delta', response.records[3].name);
    }


    // 6. TEST: NAME SORTING DESCENDING

    @IsTest
    static void testNameSortingDescending() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse response =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'DESC',
                null,
                50
            );

        Test.stopTest();

        System.assertEquals('C Delta', response.records[0].name);
        System.assertEquals('B Alpha', response.records[3].name);
    }


    // 7. TEST: CREATED DATE SORTING

    @IsTest
    static void testCreatedDateSorting() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse ascending =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'CreatedDate',
                'ASC',
                null,
                50
            );

        ObjectHierarchyController.HierarchyResponse descending =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'CreatedDate',
                'DESC',
                null,
                50
            );

        Test.stopTest();

        System.assertEquals(4, ascending.records.size());
        System.assertEquals(4, descending.records.size());

        for (
            ObjectHierarchyController.HierarchyRecord record :
            ascending.records
        ) {
            System.assertNotEquals(null, record.createdDate);
        }
    }


    // 8. TEST: KEYSET PAGINATION

    @IsTest
    static void testKeysetPagination() {

        Test.startTest();

        // First page
        ObjectHierarchyController.HierarchyResponse firstPage =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'ASC',
                null,
                2
            );

        System.assertEquals(2, firstPage.records.size());
        System.assertEquals(true, firstPage.hasMoreRecords);
        System.assertNotEquals(null, firstPage.nextCursor);

        // Second page
        ObjectHierarchyController.HierarchyResponse secondPage =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'ASC',
                firstPage.nextCursor,
                2
            );

        Test.stopTest();

        System.assertEquals(2, secondPage.records.size());
        System.assertEquals(false, secondPage.hasMoreRecords);
        System.assertEquals(null, secondPage.nextCursor);

        // Verify no duplicated records
        Set<Id> recordIds = new Set<Id>();

        for (
            ObjectHierarchyController.HierarchyRecord record :
            firstPage.records
        ) {
            recordIds.add(record.recordId);
        }

        for (
            ObjectHierarchyController.HierarchyRecord record :
            secondPage.records
        ) {
            recordIds.add(record.recordId);
        }

        System.assertEquals(4, recordIds.size());
    }


    // 9. TEST: INVALID CURSOR

    @IsTest
    static void testInvalidCursor() {

        Map<String, Object> invalidCursor =
            new Map<String, Object>();

        invalidCursor.put(
            'recordId',
            getObjectAId()
        );

        invalidCursor.put('recordType', 'Invalid');
        invalidCursor.put('nameValue', 'B Alpha');
        invalidCursor.put('sortBy', 'Name');
        invalidCursor.put('sortDirection', 'ASC');

        Boolean exceptionThrown = false;

        Test.startTest();

        try {

            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'ASC',
                JSON.serialize(invalidCursor),
                50
            );

        } catch (AuraHandledException e) {

            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }


    // 10. TEST: NULL OBJECT A ID

    @IsTest
    static void testNullObjectAId() {

        Boolean exceptionThrown = false;

        Test.startTest();

        try {

            ObjectHierarchyController.getHierarchyRecords(
                null,
                'All',
                'Name',
                'ASC',
                null,
                50
            );

        } catch (AuraHandledException e) {

            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }


    // 11. TEST: PAGE SIZE DEFAULT

    @IsTest
    static void testDefaultPageSize() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse response =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'Name',
                'ASC',
                null,
                null
            );

        Test.stopTest();

        System.assertEquals(4, response.records.size());
        System.assertEquals(false, response.hasMoreRecords);
    }


    // 12. TEST: INVALID SORT PARAMETERS

    @IsTest
    static void testInvalidSortParameters() {

        Test.startTest();

        ObjectHierarchyController.HierarchyResponse response =
            ObjectHierarchyController.getHierarchyRecords(
                getObjectAId(),
                'All',
                'InvalidField',
                'INVALID',
                null,
                50
            );

        Test.stopTest();

        System.assertEquals(4, response.records.size());
    }
}