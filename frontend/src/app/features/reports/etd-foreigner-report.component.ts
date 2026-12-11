import { Component, OnInit, computed, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { HttpClient, HttpParams } from '@angular/common/http';
import { API_BASE_URL } from '../../core/api.config';

interface EtdForeignerRow {
  personName: string;
  patientMrn: string;
  encounterDate: string;
  triageCode: string;
  triageName: string;
  nationName: string;
  diagnosis: string;
}

interface CountEntry {
  label: string;
  count: number;
  percent: number;
}

interface EtdForeignerReportResponse {
  fromDate: string;
  toDate: string;
  totalRecords: number;
  rows: EtdForeignerRow[];
}

@Component({
  selector: 'app-etd-foreigner-report',
  standalone: true,
  imports: [CommonModule, FormsModule],
  templateUrl: './etd-foreigner-report.component.html',
  // Same screen layout as the DAMA report.
  styleUrl: './dama-diagnosis-report.component.css'
})
export class EtdForeignerReportComponent implements OnInit {
  readonly reportData = signal<EtdForeignerReportResponse | null>(null);
  readonly errorMessage = signal('');
  readonly successMessage = signal('');
  readonly isLoading = signal(false);
  readonly isDownloading = signal(false);

  fromDate = this.defaultFromDate();
  toDate = this.defaultToDate();

  /** Nationality breakdown computed from the loaded rows (descending by count). */
  readonly nationBreakdown = computed(() => this.countBy((row) => row.nationName));

  /** Red / yellow zone breakdown computed from the loaded rows. */
  readonly triageBreakdown = computed(() => this.countBy((row) => row.triageName));

  readonly topNation = computed<CountEntry | null>(() => this.nationBreakdown()[0] ?? null);

  constructor(private readonly http: HttpClient) {}

  ngOnInit(): void {
    this.generate();
  }

  generate(): void {
    if (!this.validateDates()) {
      return;
    }

    this.isLoading.set(true);
    this.errorMessage.set('');
    this.successMessage.set('');

    const params = new HttpParams()
      .set('fromDate', this.fromDate)
      .set('toDate', this.toDate);

    this.http.get<EtdForeignerReportResponse>(`${API_BASE_URL}/reports/etd-foreigner`, { params }).subscribe({
      next: (response) => {
        this.reportData.set(response);
        this.isLoading.set(false);
        this.successMessage.set(`Jumpa ${response.totalRecords} rekod untuk tempoh dipilih.`);
      },
      error: (error) => {
        this.isLoading.set(false);
        this.reportData.set(null);
        this.errorMessage.set(error?.error?.message ?? 'Unable to load ETD foreigner report.');
      }
    });
  }

  downloadExcel(): void {
    if (!this.validateDates()) {
      return;
    }

    this.isDownloading.set(true);
    this.errorMessage.set('');

    const params = new HttpParams()
      .set('fromDate', this.fromDate)
      .set('toDate', this.toDate);

    this.http.get(`${API_BASE_URL}/reports/etd-foreigner/export`, {
      params,
      responseType: 'blob',
      observe: 'response'
    }).subscribe({
      next: (response) => {
        const blob = response.body;
        if (!blob) {
          this.errorMessage.set('Empty file received from server.');
          this.isDownloading.set(false);
          return;
        }

        const fileName = this.extractFileName(response.headers.get('content-disposition'))
          || `data-warga-asing-etd-${this.fromDate}-to-${this.toDate}.xls`;

        const url = window.URL.createObjectURL(blob);
        const link = document.createElement('a');
        link.href = url;
        link.download = fileName;
        link.click();
        window.URL.revokeObjectURL(url);

        this.isDownloading.set(false);
        this.successMessage.set(`Fail ${fileName} berjaya dijana.`);
      },
      error: () => {
        this.isDownloading.set(false);
        this.errorMessage.set('Unable to download Excel file.');
      }
    });
  }

  reset(): void {
    this.fromDate = this.defaultFromDate();
    this.toDate = this.defaultToDate();
    this.generate();
  }

  previewRows(): EtdForeignerRow[] {
    return this.reportData()?.rows ?? [];
  }

  triageBadge(code: string): string {
    const value = (code ?? '').toLowerCase();
    if (value === 'red') {
      return 'badge-danger';
    }
    if (value === 'yellow') {
      return 'badge-warning';
    }
    return 'badge-neutral';
  }

  private countBy(pick: (row: EtdForeignerRow) => string): CountEntry[] {
    const rows = this.previewRows();
    if (rows.length === 0) {
      return [];
    }
    const counts = new Map<string, number>();
    for (const row of rows) {
      const key = (pick(row) ?? '').trim() || 'Tidak dinyatakan';
      counts.set(key, (counts.get(key) ?? 0) + 1);
    }
    return Array.from(counts.entries())
      .map(([label, count]) => ({ label, count, percent: Math.round((count / rows.length) * 1000) / 10 }))
      .sort((a, b) => b.count - a.count || a.label.localeCompare(b.label));
  }

  private validateDates(): boolean {
    if (!this.fromDate || !this.toDate) {
      this.errorMessage.set('Please select both From Date and To Date.');
      return false;
    }
    if (this.fromDate > this.toDate) {
      this.errorMessage.set('From Date cannot be later than To Date.');
      return false;
    }
    return true;
  }

  private extractFileName(contentDisposition: string | null): string {
    if (!contentDisposition) {
      return '';
    }
    const match = /filename="?([^";]+)"?/i.exec(contentDisposition);
    return match?.[1] ?? '';
  }

  /** 1 January of the year that the default To Date falls in. */
  private defaultFromDate(): string {
    const end = this.endOfPreviousMonth();
    return this.formatLocalDate(new Date(end.getFullYear(), 0, 1));
  }

  /** Last day of the previous (complete) month. */
  private defaultToDate(): string {
    return this.formatLocalDate(this.endOfPreviousMonth());
  }

  private endOfPreviousMonth(): Date {
    const today = new Date();
    return new Date(today.getFullYear(), today.getMonth(), 0);
  }

  // Local yyyy-MM-dd; toISOString() would shift the date back a day in UTC+8.
  private formatLocalDate(date: Date): string {
    const month = String(date.getMonth() + 1).padStart(2, '0');
    const day = String(date.getDate()).padStart(2, '0');
    return `${date.getFullYear()}-${month}-${day}`;
  }
}
