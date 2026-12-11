package com.hospital.maintenance.dto;

import java.util.List;

public class EtdForeignerReportResponse {
    private String fromDate;
    private String toDate;
    private int totalRecords;
    private List<EtdForeignerRow> rows;

    public String getFromDate() {
        return fromDate;
    }

    public void setFromDate(String fromDate) {
        this.fromDate = fromDate;
    }

    public String getToDate() {
        return toDate;
    }

    public void setToDate(String toDate) {
        this.toDate = toDate;
    }

    public int getTotalRecords() {
        return totalRecords;
    }

    public void setTotalRecords(int totalRecords) {
        this.totalRecords = totalRecords;
    }

    public List<EtdForeignerRow> getRows() {
        return rows;
    }

    public void setRows(List<EtdForeignerRow> rows) {
        this.rows = rows;
    }
}
