"""
Dashboard generator for evaluation results visualization.

Creates interactive HTML dashboards with charts and tables.
"""

from typing import Dict, Any, Optional
from pathlib import Path
import json


class DashboardGenerator:
    """Generate visualization dashboards for evaluation results.
    
    Creates:
    - Interactive HTML dashboards
    - Metric trend charts
    - Comparison views
    - Cost breakdowns
    """
    
    def __init__(self):
        """Initialize dashboard generator."""
        self.template_dir = Path(__file__).parent / "templates"
    
    def create_dashboard(self, results: Dict[str, Any], output_path: Path) -> Path:
        """Create interactive HTML dashboard from evaluation results.
        
        Args:
            results: Evaluation results dictionary
            output_path: Path to save dashboard HTML
            
        Returns:
            Path to created dashboard file
        """
        # Generate HTML content
        html_content = self._generate_html(results)
        
        # Ensure parent directory exists
        output_path.parent.mkdir(parents=True, exist_ok=True)
        
        # Save dashboard
        with open(output_path, 'w') as f:
            f.write(html_content)
        
        print(f"📊 Dashboard created: {output_path}")
        return output_path
    
    def _generate_html(self, results: Dict[str, Any]) -> str:
        """Generate HTML content for dashboard.
        
        Args:
            results: Evaluation results
            
        Returns:
            HTML content string
        """
        metrics = results.get("metrics", {})
        
        # Build metrics cards HTML
        metrics_html = ""
        
        if "accuracy" in metrics:
            acc = metrics["accuracy"]
            metrics_html += self._create_metric_card(
                "Accuracy",
                f"{acc['score']:.1%}",
                f"{acc['correct']}/{acc['total']} correct",
                "green" if acc['score'] >= 0.9 else "orange"
            )
        
        if "latency" in metrics:
            lat = metrics["latency"]
            metrics_html += self._create_metric_card(
                "Latency",
                f"{lat['average']:.2f}s",
                f"p95: {lat['p95']:.2f}s",
                "green" if lat['average'] < 2.0 else "orange"
            )
        
        if "cost" in metrics:
            cost = metrics["cost"]
            metrics_html += self._create_metric_card(
                "Cost",
                f"${cost['total']:.4f}",
                f"${cost['per_query']:.4f}/query",
                "green" if cost['per_query'] < 0.05 else "orange"
            )
        
        if "groundedness" in metrics:
            ground = metrics["groundedness"]
            metrics_html += self._create_metric_card(
                "Groundedness",
                f"{ground['score']:.1%}",
                f"{ground['high_confidence']} high confidence",
                "green" if ground['score'] >= 0.85 else "orange"
            )
        
        # Build full HTML
        html = f"""
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Evaluation Dashboard - {results.get('dataset', 'Unknown')}</title>
    <style>
        body {{
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            margin: 0;
            padding: 20px;
            background-color: #f5f5f5;
        }}
        
        .header {{
            background-color: #0078d4;
            color: white;
            padding: 20px;
            border-radius: 8px;
            margin-bottom: 20px;
        }}
        
        .header h1 {{
            margin: 0;
            font-size: 28px;
        }}
        
        .header p {{
            margin: 5px 0 0 0;
            opacity: 0.9;
        }}
        
        .metrics-grid {{
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
            gap: 20px;
            margin-bottom: 20px;
        }}
        
        .metric-card {{
            background: white;
            padding: 20px;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
            border-left: 4px solid;
        }}
        
        .metric-card.green {{
            border-color: #107c10;
        }}
        
        .metric-card.orange {{
            border-color: #ff8c00;
        }}
        
        .metric-card.red {{
            border-color: #d13438;
        }}
        
        .metric-card h3 {{
            margin: 0 0 10px 0;
            color: #333;
            font-size: 14px;
            text-transform: uppercase;
            letter-spacing: 0.5px;
        }}
        
        .metric-card .value {{
            font-size: 32px;
            font-weight: bold;
            color: #0078d4;
            margin-bottom: 5px;
        }}
        
        .metric-card .subtext {{
            color: #666;
            font-size: 14px;
        }}
        
        .details {{
            background: white;
            padding: 20px;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }}
        
        .details h2 {{
            margin-top: 0;
            color: #333;
        }}
        
        .details pre {{
            background: #f5f5f5;
            padding: 15px;
            border-radius: 4px;
            overflow-x: auto;
        }}
    </style>
</head>
<body>
    <div class="header">
        <h1>📊 Evaluation Dashboard</h1>
        <p>Dataset: {results.get('dataset', 'Unknown')} | Evaluation ID: {results.get('evaluation_id', 'Unknown')}</p>
        <p>Timestamp: {results.get('timestamp', 'Unknown')} | Queries: {results.get('query_count', 0)}</p>
    </div>
    
    <div class="metrics-grid">
        {metrics_html}
    </div>
    
    <div class="details">
        <h2>📋 Detailed Results</h2>
        <pre>{json.dumps(metrics, indent=2)}</pre>
    </div>
</body>
</html>
        """
        
        return html
    
    def _create_metric_card(self, title: str, value: str, subtext: str, color: str) -> str:
        """Create HTML for a metric card.
        
        Args:
            title: Metric title
            value: Main value to display
            subtext: Additional information
            color: Card color (green, orange, red)
            
        Returns:
            HTML string for metric card
        """
        return f"""
        <div class="metric-card {color}">
            <h3>{title}</h3>
            <div class="value">{value}</div>
            <div class="subtext">{subtext}</div>
        </div>
        """
    
    def export_chart(self, results: Dict, output_path: Path, chart_type: str = "line") -> Path:
        """Export chart as PNG image.
        
        Args:
            results: Evaluation results
            output_path: Path to save chart image
            chart_type: Type of chart (line, bar, pie)
            
        Returns:
            Path to saved chart image
        """
        # Placeholder for chart export functionality
        # In production, this would use matplotlib or plotly
        print(f"📈 Chart export not yet implemented: {output_path}")
        return output_path
    
    def export_pdf(self, results: Dict, output_path: Path) -> Path:
        """Export dashboard as PDF report.
        
        Args:
            results: Evaluation results
            output_path: Path to save PDF
            
        Returns:
            Path to saved PDF
        """
        # Placeholder for PDF export functionality
        print(f"📄 PDF export not yet implemented: {output_path}")
        return output_path
    
    def export_csv(self, results: Dict, output_path: Path) -> Path:
        """Export raw data as CSV.
        
        Args:
            results: Evaluation results
            output_path: Path to save CSV
            
        Returns:
            Path to saved CSV
        """
        # Placeholder for CSV export functionality
        print(f"📊 CSV export not yet implemented: {output_path}")
        return output_path
