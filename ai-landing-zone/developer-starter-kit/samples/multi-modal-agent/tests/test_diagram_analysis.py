"""Test diagram analysis tool"""

import pytest
from tools.diagram_analysis_tool import DiagramAnalysisTool


@pytest.mark.asyncio
async def test_diagram_analysis_success(config, mock_credential, mock_ai_client, sample_image_path):
    """Test successful diagram analysis with security review."""
    # Mock response
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "diagram_type": "Azure 3-tier web application",
        "components": [
            {"name": "Application Gateway", "type": "networking"},
            {"name": "Azure AI Foundry", "type": "ai-services"},
            {"name": "Cosmos DB", "type": "database"}
        ],
        "data_flows": [
            {"source": "App Gateway", "destination": "Web VMs", "protocol": "HTTPS"}
        ],
        "security_findings": [
            {
                "severity": "MEDIUM",
                "issue": "Storage Account not using private endpoints",
                "remediation": "Enable private endpoints for Storage Account"
            }
        ],
        "cost_estimate": {
            "total_monthly": 8500,
            "breakdown": [
                {"resource": "AI Foundry", "cost": 3000},
                {"resource": "Cosmos DB", "cost": 2500}
            ]
        },
        "recommendations": [
            "Enable Azure Policy for compliance",
            "Add autoscaling for Web VMs"
        ]
    }
    '''
    
    tool = DiagramAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(
        sample_image_path,
        include_security_review=True,
        include_cost_estimate=True
    )
    
    assert result["diagram_type"] == "Azure 3-tier web application"
    assert len(result["components"]) == 3
    assert len(result["security_findings"]) == 1
    assert result["security_findings"][0]["severity"] == "MEDIUM"
    assert result["cost_estimate"]["total_monthly"] == 8500
    assert len(result["recommendations"]) == 2


@pytest.mark.asyncio
async def test_diagram_analysis_no_security_review(config, mock_credential, mock_ai_client, sample_image_path):
    """Test diagram analysis without security review."""
    # Disable security review
    config.enable_security_review = False
    
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "diagram_type": "Simple architecture",
        "components": [{"name": "VM", "type": "compute"}],
        "data_flows": [],
        "security_findings": [],
        "cost_estimate": {"total_monthly": 100},
        "recommendations": []
    }
    '''
    
    tool = DiagramAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(
        sample_image_path,
        include_security_review=False
    )
    
    assert result["diagram_type"] == "Simple architecture"
    assert len(result["components"]) == 1


@pytest.mark.asyncio
async def test_diagram_analysis_critical_security_finding(config, mock_credential, mock_ai_client, sample_image_path):
    """Test diagram analysis with critical security finding."""
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "diagram_type": "Web application",
        "components": [],
        "data_flows": [],
        "security_findings": [
            {
                "severity": "CRITICAL",
                "issue": "Public internet access to database",
                "remediation": "Use private endpoints and remove public access"
            }
        ],
        "cost_estimate": {"total_monthly": 500},
        "recommendations": []
    }
    '''
    
    tool = DiagramAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, include_security_review=True)
    
    assert len(result["security_findings"]) == 1
    assert result["security_findings"][0]["severity"] == "CRITICAL"
    assert "database" in result["security_findings"][0]["issue"].lower()
