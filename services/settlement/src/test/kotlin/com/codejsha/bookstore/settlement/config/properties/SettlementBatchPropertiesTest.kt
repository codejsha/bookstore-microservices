package com.codejsha.bookstore.settlement.config.properties

import org.junit.jupiter.api.Test
import org.springframework.boot.context.properties.bind.Binder
import org.springframework.core.env.StandardEnvironment
import org.springframework.core.env.SystemEnvironmentPropertySource
import kotlin.test.assertEquals
import kotlin.test.assertNull

class SettlementBatchPropertiesTest {

    @Test
    fun `bind_runEnvironmentVariables_populateTargetDateAndRerunId`() {
        val properties = bind(
            mapOf("SETTLEMENT_RUN_TARGETDATE" to "2026-12-03", "SETTLEMENT_RUN_RERUNID" to "manual-20261210"),
        )

        assertEquals("2026-12-03", properties.run.targetDate)
        assertEquals("manual-20261210", properties.run.rerunId)
    }

    @Test
    fun `bind_noRunEnvironmentVariables_leavesRunUnset`() {
        val properties = bind(emptyMap())

        assertNull(properties.run.targetDate)
        assertNull(properties.run.rerunId)
    }

    private fun bind(variables: Map<String, Any>): SettlementBatchProperties {
        val environment = StandardEnvironment().apply {
            propertySources.replace(
                StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME,
                SystemEnvironmentPropertySource(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME, variables),
            )
        }
        return Binder.get(environment)
            .bindOrCreate("settlement", SettlementBatchProperties::class.java)
    }
}
