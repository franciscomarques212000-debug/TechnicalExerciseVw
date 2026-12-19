public with sharing class ObjectHierarchyController {

    // =====================================================
    // 1. MAIN METHOD
    // =====================================================

    @AuraEnabled
    public static HierarchyResponse getHierarchyRecords(
        Id objectAId,
        String status,
        String sortBy,
        String sortDirection,
        String cursor,
        Integer pageSize
    ) {

        if (objectAId == null) {
            throw new AuraHandledException(
                'Object A Id is required.'
            );
        }

        // Validate sorting parameters
        sortBy = sortBy == 'CreatedDate'
            ? 'CreatedDate'
            : 'Name';

        sortDirection = sortDirection == 'DESC'
            ? 'DESC'
            : 'ASC';

        // Validate page size
        if (pageSize == null || pageSize < 1) {
            pageSize = 50;
        }

        if (pageSize > 100) {
            pageSize = 100;
        }

        // Deserialize pagination cursor
        CursorData cursorData = null;

        if (String.isNotBlank(cursor)) {

            try {

                cursorData = (CursorData) JSON.deserialize(
                    cursor,
                    CursorData.class
                );

                if (
                    cursorData == null ||
                    cursorData.recordId == null ||
                    cursorData.recordType == null ||
                    !new Set<String>{
                        'Object B', 'Object C'
                    }.contains(cursorData.recordType) ||
                    cursorData.sortBy != sortBy ||
                    cursorData.sortDirection != sortDirection ||
                    (sortBy == 'Name' &&
                        cursorData.nameValue == null) ||
                    (sortBy == 'CreatedDate' &&
                        cursorData.createdDate == null)
                ) {
                    throw new AuraHandledException(
                        'Invalid pagination cursor.'
                    );
                }

            } catch (Exception e) {

                throw new AuraHandledException(
                    'Invalid pagination cursor.'
                );
            }
        }

        Integer queryLimit = pageSize + 1;

        // Query Object B
        List<HierarchyRecord> recordsB = queryObjectB(
            objectAId,
            status,
            sortBy,
            sortDirection,
            cursorData,
            queryLimit
        );

        // Query Object C
        List<HierarchyRecord> recordsC = queryObjectC(
            objectAId,
            status,
            sortBy,
            sortDirection,
            cursorData,
            queryLimit
        );

        // Combine both result sets
        List<HierarchyRecord> records =
            new List<HierarchyRecord>();

        records.addAll(recordsB);
        records.addAll(recordsC);

        // Global sorting
        records.sort();

        // Prepare response
        HierarchyResponse response =
            new HierarchyResponse();

        response.hasMoreRecords  = records.size() > pageSize;

        // Keep only requested page size
        while (records.size() > pageSize) {
            records.remove(records.size() - 1);
        }

        response.records = records;

        // Generate next cursor
        if (response.hasMoreRecords && !records.isEmpty()) {

            HierarchyRecord lastRecord =
                records[records.size() - 1];

            CursorData nextCursor = new CursorData();

            nextCursor.recordId = lastRecord.recordId;
            nextCursor.recordType = lastRecord.recordType;
            nextCursor.nameValue = lastRecord.name;
            nextCursor.createdDate = lastRecord.createdDate;
            nextCursor.sortBy = sortBy;
            nextCursor.sortDirection = sortDirection;

            response.nextCursor = JSON.serialize(nextCursor);

        } else {

            response.nextCursor = null;
        }

        return response;
    }


    // =====================================================
    // 2. QUERY OBJECT B
    // =====================================================

    private static List<HierarchyRecord> queryObjectB(
        Id objectAId,
        String status,
        String sortBy,
        String sortDirection,
        CursorData cursorData,
        Integer queryLimit
    ) {

        String cursorName =
            cursorData == null ? null : cursorData.nameValue;

        Datetime cursorCreatedDate =
            cursorData == null ? null : cursorData.createdDate;

        Id cursorId =
            cursorData == null ? null : cursorData.recordId;

        String soql =
            'SELECT Id, Name, Status__c, CreatedDate, ' +
            'Object_A__c, Object_A__r.Name ' +
            'FROM Object_B__c ' +
            'WHERE Object_A__c = :objectAId ';

        // Status filter
        if (String.isNotBlank(status) && status != 'All') {

            soql += 'AND Status__c = :status ';
        }

        // Keyset pagination
        if (cursorData != null) {

            soql += buildCursorCondition(
                true,
                sortBy,
                sortDirection,
                cursorData
            );
        }

        soql +=
            'WITH USER_MODE ' +
            'ORDER BY ' + sortBy + ' ' + sortDirection +
            ', Id ' + sortDirection +
            ' LIMIT ' + queryLimit;

        List<SObject> results = Database.query(soql);

        List<HierarchyRecord> records =
            new List<HierarchyRecord>();

        for (SObject item : results) {

            HierarchyRecord record = new HierarchyRecord();

            record.recordId = (Id) item.get('Id');
            record.name = (String) item.get('Name');
            record.status = (String) item.get('Status__c');
            record.createdDate = (Datetime) item.get('CreatedDate');

            record.recordType = 'Object B';

            record.parentId = (Id) item.get('Object_A__c');

            SObject parent = item.getSObject('Object_A__r');

            record.parentName = parent == null
                ? null
                : (String) parent.get('Name');

            record.sortBy = sortBy;
            record.sortDirection = sortDirection;

            records.add(record);
        }

        return records;
    }


    // =====================================================
    // 3. QUERY OBJECT C
    // =====================================================

    private static List<HierarchyRecord> queryObjectC(
        Id objectAId,
        String status,
        String sortBy,
        String sortDirection,
        CursorData cursorData,
        Integer queryLimit
    ) {

        String cursorName =
            cursorData == null ? null : cursorData.nameValue;

        Datetime cursorCreatedDate =
            cursorData == null ? null : cursorData.createdDate;

        Id cursorId =
            cursorData == null ? null : cursorData.recordId;

        String soql =
            'SELECT Id, Name, Status__c, CreatedDate, ' +
            'Object_B__c, Object_B__r.Name ' +
            'FROM Object_C__c ' +
            'WHERE Object_B__r.Object_A__c = :objectAId ';

        // Status filter
        if (String.isNotBlank(status) && status != 'All') {

            soql += 'AND Status__c = :status ';
        }

        // Keyset pagination
        if (cursorData != null) {

            soql += buildCursorCondition(
                false,
                sortBy,
                sortDirection,
                cursorData
            );
        }

        soql +=
            'WITH USER_MODE ' +
            'ORDER BY ' + sortBy + ' ' + sortDirection +
            ', Id ' + sortDirection +
            ' LIMIT ' + queryLimit;

        List<SObject> results = Database.query(soql);

        List<HierarchyRecord> records =
            new List<HierarchyRecord>();

        for (SObject item : results) {

            HierarchyRecord record = new HierarchyRecord();

            record.recordId = (Id) item.get('Id');
            record.name = (String) item.get('Name');
            record.status = (String) item.get('Status__c');
            record.createdDate = (Datetime) item.get('CreatedDate');

            record.recordType = 'Object C';

            record.parentId = (Id) item.get('Object_B__c');

            SObject parent = item.getSObject('Object_B__r');

            record.parentName = parent == null
                ? null
                : (String) parent.get('Name');

            record.sortBy = sortBy;
            record.sortDirection = sortDirection;

            records.add(record);
        }

        return records;
    }


    // =====================================================
    // 4. KEYSET PAGINATION CONDITION
    // =====================================================

    private static String buildCursorCondition(
        Boolean isObjectB,
        String sortBy,
        String sortDirection,
        CursorData cursorData
    ) {

        String operator = sortDirection == 'ASC'
            ? '>'
            : '<';

        String inclusiveOperator = sortDirection == 'ASC'
            ? '>='
            : '<=';

        String comparison =
            sortBy + ' ' + operator +
            (sortBy == 'Name'
                ? ' :cursorName'
                : ' :cursorCreatedDate');

        String equality =
            sortBy + ' = ' +
            (sortBy == 'Name'
                ? ':cursorName'
                : ':cursorCreatedDate');

        Boolean cursorIsB =
            cursorData.recordType == 'Object B';

        // Object B has priority over Object C
        // when primary sorting values are identical.

        if (isObjectB && cursorIsB) {

            // B after B: compare primary value and Id
            return
                'AND (' + comparison +
                ' OR (' + equality +
                ' AND Id ' + operator + ' :cursorId)) ';

        } else if (isObjectB && !cursorIsB) {

            // B after C: only values after the cursor
            // because B has priority over C on equal values
            return 'AND ' + comparison + ' ';

        } else if (!isObjectB && cursorIsB) {

            // C after B: include equal primary values
            return
                'AND ' + sortBy + ' ' +
                inclusiveOperator +
                (sortBy == 'Name'
                    ? ' :cursorName '
                    : ' :cursorCreatedDate ');

        } else {

            // C after C: compare primary value and Id
            return
                'AND (' + comparison +
                ' OR (' + equality +
                ' AND Id ' + operator + ' :cursorId)) ';
        }
    }


    // =====================================================
    // 5. RESPONSE DTO
    // =====================================================

    public class HierarchyResponse {

        @AuraEnabled
        public List<HierarchyRecord> records { get; set; }

        @AuraEnabled
        public String nextCursor { get; set; }

        @AuraEnabled
        public Boolean hasMoreRecords { get; set; }
    }


    // =====================================================
    // 6. UNIFIED RECORD DTO
    // =====================================================

    public class HierarchyRecord implements Comparable {

        @AuraEnabled public Id recordId { get; set; }

        @AuraEnabled public String name { get; set; }

        @AuraEnabled public String status { get; set; }

        @AuraEnabled public Datetime createdDate { get; set; }

        @AuraEnabled public String recordType { get; set; }

        @AuraEnabled public Id parentId { get; set; }

        @AuraEnabled public String parentName { get; set; }

        public String sortBy;

        public String sortDirection;


        // Global sorting between Object B and Object C
        public Integer compareTo(Object otherObject) {

            HierarchyRecord other =
                (HierarchyRecord) otherObject;

            Integer comparison = 0;

            // Compare Name or CreatedDate
            if (sortBy == 'Name') {

                String thisName = name == null
                    ? ''
                    : name.toLowerCase();

                String otherName = other.name == null
                    ? ''
                    : other.name.toLowerCase();

                comparison = thisName.compareTo(otherName);

            } else {

                Long thisTime = createdDate.getTime();

                Long otherTime = other.createdDate.getTime();

                if (thisTime > otherTime) {

                    comparison = 1;

                } else if (thisTime < otherTime) {

                    comparison = -1;
                }
            }

            // Apply sorting direction
            if (sortDirection == 'DESC') {

                comparison = -comparison;
            }

            if (comparison != 0) {

                return comparison;
            }

            // Object B always comes before Object C
            Integer thisRank =
                recordType == 'Object B' ? 0 : 1;

            Integer otherRank =
                other.recordType == 'Object B' ? 0 : 1;

            if (thisRank != otherRank) {

                return thisRank < otherRank ? -1 : 1;
            }

            // Compare Id to guarantee stable ordering
            comparison = String.valueOf(recordId).compareTo(
                String.valueOf(other.recordId)
            );

            return sortDirection == 'DESC'
                ? -comparison
                : comparison;
        }
    }


    // =====================================================
    // 7. PAGINATION CURSOR DTO
    // =====================================================

    public class CursorData {

        public Id recordId;

        public String recordType;

        public String nameValue;

        public Datetime createdDate;

        public String sortBy;

        public String sortDirection;
    }
}