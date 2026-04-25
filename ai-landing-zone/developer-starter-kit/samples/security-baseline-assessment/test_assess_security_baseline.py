"""
Unit tests for security baseline assessment tool

Run tests:
    pytest test_assess_security_baseline.py -v
"""

import pytest
from datetime import datetime
from assess_security_baseline import (
    SecurityBaselineAssessor,
    SecurityFinding,
    AssessmentResults
)


class MockSecurityClient:
    """Mock Azure Security Center client for testing"""
    
    def __init__(self, mock_assessments):
        self.mock_assessments = mock_assessments
        self.assessments = self
    
    def list(self, scope):
        """Mock list assessments"""
        return self.mock_assessments


class MockAssessment:
    """Mock security assessment"""
    
    def __init__(self, name, display_name, severity, status_code, description=""):
        self.name = name
        self.display_name = display_name
        self.status = MockStatus(severity, status_code, description)
        self.id = f"/subscriptions/test/resourceGroups/test/providers/Microsoft.Security/assessments/{name}"
        self.resource_details = MockResourceDetails()


class MockStatus:
    """Mock assessment status"""
    
    def __init__(self, severity, code, description=""):
        self.severity = severity
        self.code = code
        self.description = description


class MockResourceDetails:
    """Mock resource details"""
    
    def __init__(self):
        self.source = "Azure"


@pytest.fixture
def mock_healthy_assessment():
    """Healthy assessment (no issues)"""
    return MockAssessment(
        name="test-001",
        display_name="Test Check",
        severity="High",
        status_code="Healthy"
    )


@pytest.fixture
def mock_unhealthy_assessment():
    """Unhealthy assessment (has issues)"""
    return MockAssessment(
        name="test-002",
        display_name="Storage Account Public Access",
        severity="High",
        status_code="Unhealthy",
        description="Storage account allows public access"
    )


@pytest.fixture
def mock_critical_assessment():
    """Critical assessment based on baseline"""
    return MockAssessment(
        name="test-003",
        display_name="Private Endpoints Required",
        severity="High",
        status_code="Unhealthy",
        description="Resource does not use private endpoints"
    )


def test_security_finding_creation():
    """Test SecurityFinding dataclass"""
    finding = SecurityFinding(
        id="test-001",
        severity="HIGH",
        title="Test Finding",
        description="Test description",
        resource_name="test-resource",
        resource_type="Microsoft.Storage/storageAccounts",
        remediation="Fix it",
        compliance_mappings=["GDPR Article 32"],
        cis_benchmark="3.7"
    )
    
    assert finding.id == "test-001"
    assert finding.severity == "HIGH"
    assert finding.cis_benchmark == "3.7"


def test_assessment_results_properties():
    """Test AssessmentResults property calculations"""
    findings = [
        SecurityFinding("1", "CRITICAL", "Critical Issue", "", "res1", "type1", ""),
        SecurityFinding("2", "HIGH", "High Issue", "", "res2", "type2", ""),
        SecurityFinding("3", "HIGH", "High Issue 2", "", "res3", "type3", ""),
        SecurityFinding("4", "MEDIUM", "Medium Issue", "", "res4", "type4", ""),
        SecurityFinding("5", "LOW", "Low Issue", "", "res5", "type5", ""),
    ]
    
    results = AssessmentResults(
        subscription_id="test-sub",
        resource_group="test-rg",
        assessment_date=datetime.now(),
        security_score=85.0,
        findings=findings
    )
    
    assert results.critical_count == 1
    assert results.high_count == 2
    assert results.medium_count == 1
    assert results.low_count == 1
    assert results.compliance_status == "NON-COMPLIANT"  # Has critical


def test_compliance_status_compliant():
    """Test compliance status when no critical/high findings"""
    findings = [
        SecurityFinding("1", "MEDIUM", "Medium Issue", "", "res1", "type1", ""),
        SecurityFinding("2", "LOW", "Low Issue", "", "res2", "type2", ""),
    ]
    
    results = AssessmentResults(
        subscription_id="test-sub",
        resource_group="test-rg",
        assessment_date=datetime.now(),
        security_score=95.0,
        findings=findings
    )
    
    assert results.compliance_status == "COMPLIANT"


def test_compliance_status_partial():
    """Test compliance status with many high findings"""
    findings = [
        SecurityFinding(str(i), "HIGH", f"High Issue {i}", "", f"res{i}", "type", "")
        for i in range(6)
    ]
    
    results = AssessmentResults(
        subscription_id="test-sub",
        resource_group="test-rg",
        assessment_date=datetime.now(),
        security_score=75.0,
        findings=findings
    )
    
    assert results.compliance_status == "PARTIAL"


def test_assessment_results_to_dict():
    """Test serialization to dictionary"""
    findings = [
        SecurityFinding(
            "1", "HIGH", "Test", "Description", "resource1", "type1", "Fix it",
            ["GDPR"], "3.7"
        )
    ]
    
    results = AssessmentResults(
        subscription_id="test-sub",
        resource_group="test-rg",
        assessment_date=datetime(2025, 12, 1, 12, 0, 0),
        security_score=90.0,
        findings=findings
    )
    
    result_dict = results.to_dict()
    
    assert result_dict["subscription_id"] == "test-sub"
    assert result_dict["resource_group"] == "test-rg"
    assert result_dict["security_score"] == 90.0
    assert result_dict["high_count"] == 1
    assert len(result_dict["findings"]) == 1
    assert result_dict["findings"][0]["title"] == "Test"


def test_extract_resource_name():
    """Test resource name extraction from resource ID"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg"
    )
    
    resource_id = "/subscriptions/12345/resourceGroups/test-rg/providers/Microsoft.Storage/storageAccounts/mystorageacct"
    resource_name = assessor._extract_resource_name(resource_id)
    
    assert resource_name == "mystorageacct"


def test_is_critical_check(mock_critical_assessment):
    """Test critical check detection"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg"
    )
    
    is_critical = assessor._is_critical_check(mock_critical_assessment)
    assert is_critical is True


def test_get_remediation():
    """Test remediation guidance generation"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg"
    )
    
    assessment = MockAssessment(
        name="storage-001",
        display_name="Storage Account Security",
        severity="High",
        status_code="Unhealthy"
    )
    
    remediation = assessor._get_remediation(assessment)
    assert "storage" in remediation.lower() or "review" in remediation.lower()


def test_get_compliance_mappings():
    """Test compliance mapping extraction"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg"
    )
    
    encryption_assessment = MockAssessment(
        name="enc-001",
        display_name="Encryption at Rest",
        severity="High",
        status_code="Unhealthy"
    )
    
    mappings = assessor._get_compliance_mappings(encryption_assessment)
    assert len(mappings) > 0
    assert any("GDPR" in m for m in mappings)


def test_get_cis_benchmark():
    """Test CIS benchmark reference extraction"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg"
    )
    
    tls_assessment = MockAssessment(
        name="tls-001",
        display_name="TLS Version Check",
        severity="High",
        status_code="Unhealthy"
    )
    
    cis_ref = assessor._get_cis_benchmark(tls_assessment)
    assert cis_ref == "9.4"


def test_suppressed_checks_filtering(mock_unhealthy_assessment):
    """Test that suppressed checks are filtered out"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg",
        suppressed_checks=["test-002"]
    )
    
    # Mock the security client
    assessor.security_client = MockSecurityClient([mock_unhealthy_assessment])
    
    findings = assessor._get_security_recommendations([])
    
    # Should be empty because assessment is suppressed
    assert len(findings) == 0


def test_healthy_assessments_skipped(mock_healthy_assessment):
    """Test that healthy assessments are skipped"""
    assessor = SecurityBaselineAssessor(
        subscription_id="test-sub",
        resource_group="test-rg"
    )
    
    # Mock the security client
    assessor.security_client = MockSecurityClient([mock_healthy_assessment])
    
    findings = assessor._get_security_recommendations([])
    
    # Should be empty because assessment is healthy
    assert len(findings) == 0


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
