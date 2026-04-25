"""Test image comparison tool"""

import pytest
from tools.compare_images_tool import CompareImagesTool


@pytest.mark.asyncio
async def test_image_comparison_infrastructure_changes(config, mock_credential, mock_ai_client, sample_image_path, tmp_path):
    """Test infrastructure architecture comparison."""
    # Create second image
    from PIL import Image
    image2_path = tmp_path / "after.png"
    img = Image.new('RGB', (100, 100), color='blue')
    img.save(image2_path)
    
    # Mock response
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "difference_count": 8,
        "additions": [
            "Azure Key Vault",
            "Private Endpoints (3)",
            "Network Security Groups"
        ],
        "removals": [
            "Public IP on database"
        ],
        "modifications": [
            "Storage Account - Added private endpoint",
            "VM Scale Set - Increased capacity from 2 to 5 instances"
        ],
        "cost_impact": {
            "change": "+$3,200/month",
            "percentage": "+37.6%"
        },
        "security_impact": "improved",
        "performance_impact": "improved",
        "improvements": [
            "Added Key Vault for secret management",
            "Removed public internet access to database",
            "Added private endpoints for secure communication"
        ],
        "regressions": [],
        "recommendations": [
            "Monitor increased costs from additional resources",
            "Verify NSG rules are correctly configured",
            "Test private endpoint connectivity"
        ]
    }
    '''
    
    tool = CompareImagesTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(
        sample_image_path,
        str(image2_path),
        analysis_type="infrastructure_changes"
    )
    
    assert result["difference_count"] == 8
    assert len(result["additions"]) == 3
    assert len(result["removals"]) == 1
    assert len(result["modifications"]) == 2
    assert result["cost_impact"]["change"] == "+$3,200/month"
    assert result["security_impact"] == "improved"
    assert len(result["improvements"]) == 3
    assert len(result["regressions"]) == 0


@pytest.mark.asyncio
async def test_image_comparison_general_differences(config, mock_credential, mock_ai_client, sample_image_path, tmp_path):
    """Test general visual differences comparison."""
    # Create second image
    from PIL import Image
    image2_path = tmp_path / "modified.png"
    img = Image.new('RGB', (100, 100), color='green')
    img.save(image2_path)
    
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "difference_count": 1,
        "additions": [],
        "removals": [],
        "modifications": ["Color changed from red to green"],
        "cost_impact": {"change": "$0", "percentage": "0%"},
        "security_impact": "unchanged",
        "performance_impact": "unchanged",
        "improvements": [],
        "regressions": [],
        "recommendations": []
    }
    '''
    
    tool = CompareImagesTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(
        sample_image_path,
        str(image2_path),
        analysis_type="general"
    )
    
    assert result["difference_count"] == 1
    assert len(result["modifications"]) == 1
    assert "green" in result["modifications"][0].lower()


@pytest.mark.asyncio
async def test_image_comparison_no_changes(config, mock_credential, mock_ai_client, sample_image_path):
    """Test comparison with no differences."""
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "difference_count": 0,
        "additions": [],
        "removals": [],
        "modifications": [],
        "cost_impact": {"change": "$0", "percentage": "0%"},
        "security_impact": "unchanged",
        "performance_impact": "unchanged",
        "improvements": [],
        "regressions": [],
        "recommendations": ["No changes detected - architectures are identical"]
    }
    '''
    
    tool = CompareImagesTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(
        sample_image_path,
        sample_image_path,  # Same image
        analysis_type="infrastructure_changes"
    )
    
    assert result["difference_count"] == 0
    assert len(result["additions"]) == 0
    assert len(result["removals"]) == 0


@pytest.mark.asyncio
async def test_image_comparison_with_regressions(config, mock_credential, mock_ai_client, sample_image_path, tmp_path):
    """Test comparison with negative changes (regressions)."""
    from PIL import Image
    image2_path = tmp_path / "worse.png"
    img = Image.new('RGB', (100, 100), color='yellow')
    img.save(image2_path)
    
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "difference_count": 4,
        "additions": [],
        "removals": [
            "Azure Key Vault",
            "Private Endpoints"
        ],
        "modifications": [
            "Database - Added public IP (was private)",
            "Storage Account - Removed encryption"
        ],
        "cost_impact": {"change": "-$800/month", "percentage": "-9.4%"},
        "security_impact": "degraded",
        "performance_impact": "unchanged",
        "improvements": [],
        "regressions": [
            "Removed Key Vault - secrets now in configuration",
            "Database exposed to public internet",
            "Storage Account encryption disabled"
        ],
        "recommendations": [
            "CRITICAL: Re-enable private endpoints for database",
            "CRITICAL: Re-enable Storage Account encryption",
            "Add Key Vault back for secret management"
        ]
    }
    '''
    
    tool = CompareImagesTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(
        sample_image_path,
        str(image2_path),
        analysis_type="infrastructure_changes"
    )
    
    assert result["difference_count"] == 4
    assert result["security_impact"] == "degraded"
    assert len(result["regressions"]) == 3
    assert len(result["improvements"]) == 0
    assert "CRITICAL" in result["recommendations"][0]
