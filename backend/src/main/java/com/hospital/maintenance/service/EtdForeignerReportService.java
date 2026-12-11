package com.hospital.maintenance.service;

import com.hospital.maintenance.dto.EtdForeignerReportResponse;
import com.hospital.maintenance.dto.EtdForeignerRow;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;

import java.nio.charset.Charset;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * ETD visits triaged to the red / yellow zones for non-citizens (encounters.citizenship = 'N'),
 * with all active diagnoses of each visit joined into one column.
 */
@Service
public class EtdForeignerReportService {

    private static final Charset UTF8 = Charset.forName("UTF-8");

    private final NamedParameterJdbcTemplate namedParameterJdbcTemplate;

    public EtdForeignerReportService(NamedParameterJdbcTemplate namedParameterJdbcTemplate) {
        this.namedParameterJdbcTemplate = namedParameterJdbcTemplate;
    }

    public EtdForeignerReportResponse loadReport(String fromDate, String toDate) {
        validateDates(fromDate, toDate);

        List<EtdForeignerRow> rows = loadRows(fromDate, toDate);
        EtdForeignerReportResponse response = new EtdForeignerReportResponse();
        response.setFromDate(fromDate);
        response.setToDate(toDate);
        response.setTotalRecords(rows.size());
        response.setRows(rows);
        return response;
    }

    public byte[] exportExcel(String fromDate, String toDate) {
        validateDates(fromDate, toDate);
        List<EtdForeignerRow> rows = loadRows(fromDate, toDate);
        return buildExcelHtml(rows, fromDate, toDate).getBytes(UTF8);
    }

    private List<EtdForeignerRow> loadRows(String fromDate, String toDate) {
        String sql = "SELECT b.person_name, a.patient_mrn, "
                + "DATE_FORMAT(e.encounter_timestamp, '%Y-%m-%d %H:%i') AS encounter_date, "
                + "e.triage_code, t.triage_name, p.nation_name, "
                + "GROUP_CONCAT(DISTINCT CONCAT_WS(' - ', NULLIF(TRIM(n.diagnosis_icd10), ''), NULLIF(TRIM(n.diagnosis_clinical), '')) "
                + "ORDER BY n.diagnosis_id SEPARATOR '; ') AS diagnosis "
                + "FROM encounters e "
                + "INNER JOIN patients a ON a.patient_id = e.patient_id "
                + "INNER JOIN persons b ON b.person_id = a.person_id "
                + "INNER JOIN ref_triage t ON t.triage_code = e.triage_code "
                + "INNER JOIN ref_nations p ON p.nation_code = b.nation_code "
                + "LEFT JOIN enc_diagnosis n ON n.encounter_id = e.encounter_id AND n.diagnosis_inactive = 0 "
                + "WHERE e.domain_code = 'ED' "
                + "AND e.encounter_status = 1 "
                + "AND e.encounter_timestamp >= STR_TO_DATE(:fromDate, '%Y-%m-%d') "
                + "AND e.encounter_timestamp < DATE_ADD(STR_TO_DATE(:toDate, '%Y-%m-%d'), INTERVAL 1 DAY) "
                + "AND e.triage_code IN ('yellow', 'red') "
                + "AND e.citizenship = 'N' "
                + "GROUP BY e.encounter_id "
                + "ORDER BY e.encounter_timestamp";

        return namedParameterJdbcTemplate.query(sql,
                new MapSqlParameterSource()
                        .addValue("fromDate", fromDate)
                        .addValue("toDate", toDate),
                new RowMapper<EtdForeignerRow>() {
                    @Override
                    public EtdForeignerRow mapRow(ResultSet rs, int rowNum) throws SQLException {
                        EtdForeignerRow row = new EtdForeignerRow();
                        row.setPersonName(rs.getString("person_name"));
                        row.setPatientMrn(rs.getString("patient_mrn"));
                        row.setEncounterDate(rs.getString("encounter_date"));
                        row.setTriageCode(rs.getString("triage_code"));
                        row.setTriageName(rs.getString("triage_name"));
                        row.setNationName(rs.getString("nation_name"));
                        row.setDiagnosis(rs.getString("diagnosis"));
                        return row;
                    }
                });
    }

    private void validateDates(String fromDate, String toDate) {
        if (fromDate == null || fromDate.trim().isEmpty() || toDate == null || toDate.trim().isEmpty()) {
            throw new IllegalArgumentException("Please provide both From Date and To Date.");
        }
        if (fromDate.compareTo(toDate) > 0) {
            throw new IllegalArgumentException("From Date cannot be later than To Date.");
        }
    }

    private String buildExcelHtml(List<EtdForeignerRow> rows, String fromDate, String toDate) {
        String[] headers = new String[] {"Bil", "Nama", "MRN", "Tarikh Kedatangan", "Zon Triage", "Negara", "Diagnosis"};
        StringBuilder html = new StringBuilder();
        html.append("<html><head><meta charset=\"UTF-8\"></head><body>");
        html.append("<table border=\"1\">\n");
        html.append("<tr><th colspan=\"").append(headers.length).append("\">Data Warga Asing ETD (Zon Merah &amp; Kuning)</th></tr>\n");
        html.append("<tr><th colspan=\"").append(headers.length).append("\">Tempoh: ").append(escape(fromDate)).append(" hingga ").append(escape(toDate)).append("</th></tr>\n");
        html.append("<tr>");
        for (int i = 0; i < headers.length; i++) {
            html.append("<th>").append(escape(headers[i])).append("</th>");
        }
        html.append("</tr>\n");

        for (int i = 0; i < rows.size(); i++) {
            EtdForeignerRow row = rows.get(i);
            html.append("<tr>");
            html.append("<td>").append(i + 1).append("</td>");
            html.append("<td>").append(escape(row.getPersonName())).append("</td>");
            // Text format keeps leading zeros in the MRN when opened in Excel.
            html.append("<td style=\"mso-number-format:'\\@'\">").append(escape(row.getPatientMrn())).append("</td>");
            html.append("<td>").append(escape(row.getEncounterDate())).append("</td>");
            html.append("<td>").append(escape(row.getTriageName())).append("</td>");
            html.append("<td>").append(escape(row.getNationName())).append("</td>");
            html.append("<td>").append(escape(row.getDiagnosis())).append("</td>");
            html.append("</tr>\n");
        }

        if (rows.isEmpty()) {
            html.append("<tr><td colspan=\"").append(headers.length).append("\">No data found.</td></tr>");
        }

        html.append("</table></body></html>");
        return html.toString();
    }

    private String escape(String value) {
        if (value == null) {
            return "";
        }
        return value.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;");
    }
}
