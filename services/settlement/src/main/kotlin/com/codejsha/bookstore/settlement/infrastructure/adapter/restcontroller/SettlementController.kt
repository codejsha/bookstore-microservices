package com.codejsha.bookstore.settlement.infrastructure.adapter.restcontroller

import com.codejsha.bookstore.generated.application.port.openapi.api.SettlementApi
import com.codejsha.bookstore.generated.application.port.openapi.model.SettlementFindAllResponse
import com.codejsha.bookstore.generated.application.port.openapi.model.SettlementFindResponse
import com.codejsha.bookstore.generated.application.port.openapi.model.SettlementStatus
import com.codejsha.bookstore.settlement.application.usecase.SettlementUseCase
import com.codejsha.bookstore.settlement.domain.model.option.SettlementQueryOption
import com.codejsha.bookstore.settlement.infrastructure.support.auth.HttpPrincipalResolver
import com.codejsha.bookstore.settlement.infrastructure.support.auth.Principal
import com.codejsha.bookstore.settlement.infrastructure.support.auth.assertStaff
import com.codejsha.platform.shared.data.ActorContext
import com.codejsha.platform.shared.data.ActorType
import org.springframework.data.domain.Pageable
import org.springframework.http.ResponseEntity
import org.springframework.web.bind.annotation.RestController
import java.time.LocalDate
import java.util.UUID

@RestController
class SettlementController(
    private val settlementUseCase: SettlementUseCase,
    private val principalResolver: HttpPrincipalResolver,
) : SettlementApi {

    override fun settlementsGetAll(
        date: LocalDate?,
        status: SettlementStatus?,
        pageable: Pageable?,
    ): ResponseEntity<SettlementFindAllResponse> {
        val principal = principalResolver.require().also { it.assertStaff() }
        val option = SettlementQueryOption(settlementDate = date, status = status?.value)
        val context = buildContext(principal)
        val result = settlementUseCase.findAllSettlements(option, pageable ?: Pageable.unpaged(), context)
        return ResponseEntity.ok(
            SettlementFindAllResponse(
                total = result.totalElements,
                items = result.content.map { toSettlementFindResponse(it) },
            )
        )
    }

    override fun settlementsRead(settlementUid: String): ResponseEntity<SettlementFindResponse> {
        val principal = principalResolver.require().also { it.assertStaff() }
        val context = buildContext(principal)
        val settlement = settlementUseCase.findSettlement(UUID.fromString(settlementUid), context)
        return ResponseEntity.ok(toSettlementFindResponse(settlement))
    }

    private fun buildContext(principal: Principal) =
        ActorContext(actorId = 0L, ActorType.USER)
}
