import "@typespec/http";

using Http;

namespace SettlementService;

@route("/api/v1/settlements")
@tag("Settlement")
@useAuth(BearerAuth)
interface Settlements {
  @doc("Find settlement buckets, optionally filtered by date and status")
  @get
  getAll(
    @query date?: plainDate,
    @query status?: SettlementStatus,
    @query size?: Size,
    @query page?: Page,
    @query sort?: Sort,
  ): SettlementFindAllResponse;

  @doc("Find a settlement bucket with its contributing detail lines")
  @route("{settlementUid}")
  @get
  read(@path settlementUid: uuid): SettlementFindResponse | NotFoundError;
}
