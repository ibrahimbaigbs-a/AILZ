"""Test chart analysis tool"""

import pytest
from tools.chart_analysis_tool import ChartAnalysisTool


@pytest.mark.asyncio
async def test_chart_analysis_with_anomalies(config, mock_credential, mock_ai_client, sample_image_path):
    """Test chart analysis with anomaly detection."""
    # Mock response with anomalies
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "chart_type": "line_chart",
        "title": "API Response Time (ms)",
        "axes": {
            "x": {"label": "Time", "range": "00:00 - 23:59"},
            "y": {"label": "Response Time (ms)", "range": "0 - 500"}
        },
        "data_series": [
            {"timestamp": "00:00", "value": 120},
            {"timestamp": "12:00", "value": 145},
            {"timestamp": "18:00", "value": 450}
        ],
        "data_insights": {
            "metric": "response_time_ms",
            "average": 145,
            "min": 110,
            "max": 450,
            "trend": "increasing"
        },
        "anomalies": [
            {
                "timestamp": "18:00",
                "value": 450,
                "description": "Response time spike (3.1 standard deviations above mean)",
                "severity": "high"
            }
        ],
        "recommendations": [
            "Investigate performance degradation at 18:00",
            "Consider autoscaling to handle peak load"
        ]
    }
    '''
    
    tool = ChartAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, detect_anomalies=True)
    
    assert result["chart_type"] == "line_chart"
    assert result["title"] == "API Response Time (ms)"
    assert result["data_insights"]["average"] == 145
    assert result["data_insights"]["trend"] == "increasing"
    assert len(result["anomalies"]) == 1
    assert result["anomalies"][0]["severity"] == "high"
    assert len(result["recommendations"]) == 2


@pytest.mark.asyncio
async def test_chart_analysis_no_anomalies(config, mock_credential, mock_ai_client, sample_image_path):
    """Test chart analysis without anomalies."""
    # Disable anomaly detection
    config.detect_anomalies = False
    
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "chart_type": "bar_chart",
        "title": "Monthly Sales",
        "axes": {"x": {"label": "Month"}, "y": {"label": "Sales ($)"}},
        "data_series": [],
        "data_insights": {"average": 50000, "trend": "stable"},
        "anomalies": [],
        "recommendations": []
    }
    '''
    
    tool = ChartAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, detect_anomalies=False)
    
    assert result["chart_type"] == "bar_chart"
    assert len(result["anomalies"]) == 0


@pytest.mark.asyncio
async def test_chart_analysis_multiple_anomalies(config, mock_credential, mock_ai_client, sample_image_path):
    """Test chart analysis with multiple anomalies."""
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "chart_type": "line_chart",
        "title": "Server CPU Usage (%)",
        "axes": {},
        "data_series": [],
        "data_insights": {"average": 45, "trend": "fluctuating"},
        "anomalies": [
            {
                "timestamp": "02:15",
                "value": 95,
                "description": "CPU spike during backup",
                "severity": "medium"
            },
            {
                "timestamp": "14:30",
                "value": 98,
                "description": "CPU spike during peak traffic",
                "severity": "high"
            }
        ],
        "recommendations": [
            "Schedule backups during off-peak hours",
            "Enable autoscaling for peak traffic"
        ]
    }
    '''
    
    tool = ChartAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, detect_anomalies=True)
    
    assert len(result["anomalies"]) == 2
    assert result["anomalies"][0]["severity"] == "medium"
    assert result["anomalies"][1]["severity"] == "high"
