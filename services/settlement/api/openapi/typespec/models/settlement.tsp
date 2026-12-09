import "@typespec/http";

using Http;

namespace SettlementService;

// ─── Enums ──────────────────────────────────────────────────────────────────

enum SettlementStatus {
  OPEN,
  CONFIRMED,
  DISCREPANCY,
}

enum SettlementSourceType {
  PAYMENT,
  REFUND,
}

// ─── Settlement models ──────────────────────────────────────────────────────

@doc("A single reconciled sales-close bucket, keyed by (date, currency, payment method).")
model SettlementFindResponse {
  uid: uuid;
  settlement_date: plainDate;
  currency: string;
  payment_method?: string;

  @doc("Captured payment total in the smallest currency unit.")
  gross_amount: int64;

  refund_amount: int64;
  fee_amount: int64;
  net_amount: int64;
  payment_count: int32;
  refund_count: int32;
  status: SettlementStatus;
  details?: SettlementDetailResponse[];
  created_at: utcDateTime;
  updated_at?: utcDateTime;
}

@doc("A single payment or refund line contributing to a settlement bucket.")
model SettlementDetailResponse {
  uid: uuid;
  source_type: SettlementSourceType;

  @doc("payments.payment_id or refunds.refund_id from the payment service.")
  source_id: string;

  payment_id: string;

  @doc("Signed amount in the smallest currency unit; refunds are negative.")
  amount: int64;

  currency: string;
  payment_method?: string;
  occurred_at: utcDateTime;
}

model SettlementFindAllResponse is PaginatedResponse<SettlementFindResponse>;
