import { LightningElement, api } from 'lwc';
import getHierarchyRecords from '@salesforce/apex/ObjectHierarchyController.getHierarchyRecords';

const PAGE_SIZE = 50;

export default class ObjectHierarchy extends LightningElement {

    @api recordId;

    records = [];
    nextCursor;
    hasMoreRecords = false;

    isLoading = false;
    errorMessage;

    selectedStatus = 'All';
    sortBy = 'Name';
    sortDirection = 'ASC';

    statusOptions = [
        { label: 'All', value: 'All' },
        { label: 'New', value: 'New' },
        { label: 'In Progress', value: 'In Progress' },
        { label: 'Completed', value: 'Completed' },
        { label: 'Closed', value: 'Closed' }
    ];

    sortOptions = [
        { label: 'Name', value: 'Name' },
        { label: 'Created Date', value: 'CreatedDate' }
    ];

    directionOptions = [
        { label: 'Ascending', value: 'ASC' },
        { label: 'Descending', value: 'DESC' }
    ];

    connectedCallback() {
        this.loadRecords(true);
    }

    get hasRecords() {
        return this.records.length > 0;
    }

    get showEmptyState() {
        return !this.isLoading &&
            !this.errorMessage &&
            this.records.length === 0;
    }

    async loadRecords(reset = false) {

        if (!this.recordId || this.isLoading) {
            return;
        }

        this.isLoading = true;
        this.errorMessage = undefined;

        if (reset) {
            this.records = [];
            this.nextCursor = null;
            this.hasMoreRecords = false;
        }

        try {

            const result = await getHierarchyRecords({
                objectAId: this.recordId,
                status: this.selectedStatus,
                sortBy: this.sortBy,
                sortDirection: this.sortDirection,
                pageSize: PAGE_SIZE,
                cursor: reset ? null : this.nextCursor
            });

            const newRecords = result.records.map(record => ({
                ...record,
                recordUrl: '/' + record.recordId
            }));

            this.records = reset
                ? newRecords
                : [...this.records, ...newRecords];

            this.nextCursor = result.nextCursor;
            this.hasMoreRecords = result.hasMoreRecords;

        } catch (error) {

            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'An unexpected error occurred.';

        } finally {
            this.isLoading = false;
        }
    }

    handleStatusChange(event) {
        this.selectedStatus = event.detail.value;
        this.loadRecords(true);
    }

    handleSortChange(event) {
        this.sortBy = event.detail.value;
        this.loadRecords(true);
    }

    handleDirectionChange(event) {
        this.sortDirection = event.detail.value;
        this.loadRecords(true);
    }

    handleLoadMore() {
        this.loadRecords(false);
    }
}