package com.codejsha.bookstore.settlement.support

import com.codejsha.bookstore.settlement.application.port.PgReconciliationPort
import com.codejsha.bookstore.settlement.application.port.SettlementRunLock
import com.codejsha.bookstore.settlement.application.usecase.SettlementUseCase
import org.junit.jupiter.api.Test
import org.springframework.batch.core.job.Job
import org.springframework.batch.core.launch.JobOperator
import org.springframework.batch.core.repository.JobRepository
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.context.SpringBootTest
import org.springframework.context.ApplicationContext
import kotlin.test.assertEquals
import kotlin.test.assertFalse

@SpringBootTest(
    properties = [
        "spring.flyway.enabled=false",
        "management.otlp.metrics.export.enabled=false",
        "spring.datasource.url=jdbc:postgresql://localhost:1/settlement_db",
        "spring.datasource.username=unused",
        "spring.datasource.password=unused",
    ],
)
class SettlementApiContextTest {

    @Autowired
    private lateinit var context: ApplicationContext

    @Test
    fun `context_batchFlagUnset_servesQueriesWithoutBatchOrPaymentDbBeans`() {
        assertEquals(1, context.getBeanNamesForType(SettlementUseCase::class.java).size)
        assertFalse(context.containsBean("paymentDataSource"))
        listOf(
            Job::class.java,
            JobRepository::class.java,
            JobOperator::class.java,
            SettlementRunLock::class.java,
            PgReconciliationPort::class.java,
        ).forEach { type ->
            assertEquals(0, context.getBeanNamesForType(type).size, "unexpected ${type.simpleName} bean")
        }
    }
}
