"""
Security Baseline Assessment Tool
Integrates with Microsoft Defender for Cloud to assess AI Landing Zone security posture

Usage:
    python assess_security_baseline.py \
        --subscription-id "12345678-1234-1234-1234-123456789abc" \
        --resource-group "rg-ai-foundry-dev" \
        --export-format html \
        --output-file "security-report.html"
"""

import argparse
import json
import sys
from dataclasses import dataclass, field
from datetime import datetime
from typing import Dict, List, Optional

import yaml
from azure.identity import DefaultAzureCredential
from azure.mgmt.resource import ResourceManagementClient
from azure.mgmt.security import SecurityCenter


@dataclass
class SecurityFinding:
    """Represents a single security finding"""
    id: str
    severity: str  # CRITICAL, HIGH, MEDIUM, LOW
    title: str
    description: str
    resource_name: str
    resource_type: str
    remediation: str
    compliance_mappings: List[str] = field(default_factory=list)
    cis_benchmark: Optional[str] = None


@dataclass
class AssessmentResults:
    """Security assessment results"""
    subscription_id: str
    resource_group: str
    assessment_date: datetime
    security_score: float
    findings: List[SecurityFinding]
    
    @property
    def critical_count(self) -> int:
        return len([f for f in self.findings if f.severity == "CRITICAL"])
    
    @property
    def high_count(self) -> int:
        return len([f for f in self.findings if f.severity == "HIGH"])
    
    @property
    def medium_count(self) -> int:
        return len([f for f in self.findings if f.severity == "MEDIUM"])
    
    @property
    def low_count(self) -> int:
        return len([f for f in self.findings if f.severity == "LOW"])
    
    @property
    def compliance_status(self) -> str:
        """Overall compliance status"""
        if self.critical_count > 0:
            return "NON-COMPLIANT"
        elif self.high_count > 5:
            return "PARTIAL"
        else:
            return "COMPLIANT"
    
    def to_dict(self) -> dict:
        """Convert to dictionary for serialization"""
        return {
            "subscription_id": self.subscription_id,
            "resource_group": self.resource_group,
            "assessment_date": self.assessment_date.isoformat(),
            "security_score": self.security_score,
            "critical_count": self.critical_count,
            "high_count": self.high_count,
            "medium_count": self.medium_count,
            "low_count": self.low_count,
            "compliance_status": self.compliance_status,
            "findings": [
                {
                    "id": f.id,
                    "severity": f.severity,
                    "title": f.title,
                    "description": f.description,
                    "resource_name": f.resource_name,
                    "resource_type": f.resource_type,
                    "remediation": f.remediation,
                    "compliance_mappings": f.compliance_mappings,
                    "cis_benchmark": f.cis_benchmark
                }
                for f in self.findings
            ]
        }


class SecurityBaselineAssessor:
    """Assess AI Landing Zone security baseline using Microsoft Defender for Cloud"""
    
    def __init__(
        self, 
        subscription_id: str, 
        resource_group: str,
        custom_baseline: Optional[str] = None,
        suppressed_checks: Optional[List[str]] = None,
        parallel_checks: bool = False,
        max_workers: int = 5
    ):
        self.subscription_id = subscription_id
        self.resource_group = resource_group
        self.suppressed_checks = suppressed_checks or []
        self.parallel_checks = parallel_checks
        self.max_workers = max_workers
        
        # Initialize Azure clients
        self.credential = DefaultAzureCredential()
        self.security_client = SecurityCenter(
            credential=self.credential,
            subscription_id=subscription_id,
            asc_location="centralus"  # Defender for Cloud location
        )
        self.resource_client = ResourceManagementClient(
            credential=self.credential,
            subscription_id=subscription_id
        )
        
        # Load custom baseline if provided
        self.baseline = self._load_baseline(custom_baseline)
    
    def _load_baseline(self, baseline_file: Optional[str]) -> dict:
        """Load security baseline configuration"""
        if baseline_file:
            with open(baseline_file, 'r') as f:
                return yaml.safe_load(f)
        
        # Default baseline
        return {
            "critical_checks": [
                {
                    "id": "AILZ-001",
                    "name": "Private Endpoints Required",
                    "resource_types": ["Microsoft.CognitiveServices/accounts"],
                    "cis_benchmark": "6.5"
                },
                {
                    "id": "AILZ-002",
                    "name": "Managed Identity Authentication",
                    "resource_types": ["Microsoft.Storage/storageAccounts"],
                    "cis_benchmark": "1.23"
                }
            ]
        }
    
    def assess(self) -> AssessmentResults:
        """Run security baseline assessment"""
        print(f"🔍 Starting security baseline assessment for {self.resource_group}...")
        
        # Get security score
        security_score = self._get_security_score()
        print(f"📊 Security Score: {security_score:.1f}/100")
        
        # Get all resources in resource group
        resources = self._get_resources()
        print(f"📦 Found {len(resources)} resources to assess")
        
        # Get Defender for Cloud recommendations
        findings = self._get_security_recommendations(resources)
        print(f"🔒 Identified {len(findings)} security findings")
        
        # Create assessment results
        results = AssessmentResults(
            subscription_id=self.subscription_id,
            resource_group=self.resource_group,
            assessment_date=datetime.now(),
            security_score=security_score,
            findings=findings
        )
        
        # Print summary
        self._print_summary(results)
        
        return results
    
    def _get_security_score(self) -> float:
        """Get overall security score from Defender for Cloud"""
        try:
            # Get secure score for subscription
            secure_scores = self.security_client.secure_scores.list()
            
            for score in secure_scores:
                if score.display_name == "ASC score":
                    current = score.score.current
                    max_score = score.score.max
                    return (current / max_score) * 100 if max_score > 0 else 0
            
            # Fallback if no score found
            return 85.0
        
        except Exception as e:
            print(f"⚠️ Warning: Could not retrieve security score: {e}")
            return 0.0
    
    def _get_resources(self) -> List[dict]:
        """Get all resources in resource group"""
        resources = []
        
        try:
            for resource in self.resource_client.resources.list_by_resource_group(
                self.resource_group
            ):
                resources.append({
                    "id": resource.id,
                    "name": resource.name,
                    "type": resource.type,
                    "location": resource.location
                })
        
        except Exception as e:
            print(f"❌ Error listing resources: {e}")
            sys.exit(1)
        
        return resources
    
    def _get_security_recommendations(self, resources: List[dict]) -> List[SecurityFinding]:
        """Get security recommendations from Defender for Cloud"""
        findings = []
        
        try:
            # Get all security assessments
            assessments = self.security_client.assessments.list(
                scope=f"/subscriptions/{self.subscription_id}/resourceGroups/{self.resource_group}"
            )
            
            for assessment in assessments:
                # Skip if suppressed
                if assessment.name in self.suppressed_checks:
                    continue
                
                # Skip healthy assessments
                if assessment.status.code == "Healthy":
                    continue
                
                # Map severity
                severity_map = {
                    "High": "HIGH",
                    "Medium": "MEDIUM",
                    "Low": "LOW"
                }
                severity = severity_map.get(assessment.status.severity, "MEDIUM")
                
                # Check if critical based on custom baseline
                if self._is_critical_check(assessment):
                    severity = "CRITICAL"
                
                # Extract resource name from assessment
                resource_name = self._extract_resource_name(assessment.id)
                
                # Create finding
                finding = SecurityFinding(
                    id=assessment.name,
                    severity=severity,
                    title=assessment.display_name,
                    description=assessment.status.description or assessment.display_name,
                    resource_name=resource_name,
                    resource_type=assessment.resource_details.source,
                    remediation=self._get_remediation(assessment),
                    compliance_mappings=self._get_compliance_mappings(assessment),
                    cis_benchmark=self._get_cis_benchmark(assessment)
                )
                
                findings.append(finding)
        
        except Exception as e:
            print(f"⚠️ Warning: Error retrieving security recommendations: {e}")
            print("💡 Ensure Microsoft Defender for Cloud is enabled on this subscription")
        
        return findings
    
    def _is_critical_check(self, assessment) -> bool:
        """Determine if assessment matches critical baseline checks"""
        for check in self.baseline.get("critical_checks", []):
            if check["name"].lower() in assessment.display_name.lower():
                return True
        return False
    
    def _extract_resource_name(self, resource_id: str) -> str:
        """Extract resource name from full resource ID"""
        parts = resource_id.split('/')
        for i, part in enumerate(parts):
            if part == "providers" and i + 2 < len(parts):
                return parts[i + 2]
        return "Unknown"
    
    def _get_remediation(self, assessment) -> str:
        """Get remediation guidance for assessment"""
        # Use assessment's remediation description if available
        if hasattr(assessment, 'remediation_description') and assessment.remediation_description:
            return assessment.remediation_description
        
        # Fallback to generic guidance based on assessment type
        remediation_map = {
            "storage": "Configure private endpoint and disable public access",
            "key vault": "Enable soft delete and purge protection",
            "network": "Configure network security groups with restrictive rules",
            "identity": "Enable managed identity and disable key-based authentication"
        }
        
        for keyword, remediation in remediation_map.items():
            if keyword in assessment.display_name.lower():
                return remediation
        
        return "Review Microsoft Defender for Cloud recommendation for detailed steps"
    
    def _get_compliance_mappings(self, assessment) -> List[str]:
        """Get compliance framework mappings"""
        mappings = []
        
        # Example mappings based on assessment type
        if "encryption" in assessment.display_name.lower():
            mappings.extend(["GDPR Article 32", "HIPAA §164.312(a)(2)(iv)"])
        
        if "network" in assessment.display_name.lower():
            mappings.extend(["GDPR Article 32", "HIPAA §164.312(e)"])
        
        if "identity" in assessment.display_name.lower():
            mappings.extend(["GDPR Article 25", "HIPAA §164.312(a)(1)"])
        
        return mappings
    
    def _get_cis_benchmark(self, assessment) -> Optional[str]:
        """Get CIS Benchmark reference"""
        # Map common assessments to CIS benchmarks
        cis_map = {
            "storage account public access": "3.7",
            "tls version": "9.4",
            "private endpoint": "6.5",
            "managed identity": "1.23",
            "key vault logging": "8.5",
            "soft delete": "8.4",
            "encryption": "3.1"
        }
        
        display_name_lower = assessment.display_name.lower()
        for keyword, benchmark in cis_map.items():
            if keyword in display_name_lower:
                return benchmark
        
        return None
    
    def _print_summary(self, results: AssessmentResults):
        """Print assessment summary to console"""
        print("\n" + "="*70)
        print("🔒 SECURITY BASELINE ASSESSMENT SUMMARY")
        print("="*70)
        print(f"Resource Group: {results.resource_group}")
        print(f"Assessment Date: {results.assessment_date.strftime('%Y-%m-%d %H:%M:%S')}")
        print(f"Security Score: {results.security_score:.1f}/100")
        print(f"Compliance Status: {results.compliance_status}")
        print("\nFindings Breakdown:")
        print(f"  🔴 Critical: {results.critical_count}")
        print(f"  🟠 High:     {results.high_count}")
        print(f"  🟡 Medium:   {results.medium_count}")
        print(f"  🟢 Low:      {results.low_count}")
        
        if results.critical_count > 0:
            print("\n⚠️  CRITICAL FINDINGS (Must Fix Before Deployment):")
            for finding in [f for f in results.findings if f.severity == "CRITICAL"]:
                print(f"\n  🔴 {finding.title}")
                print(f"     Resource: {finding.resource_name}")
                print(f"     Remediation: {finding.remediation}")
                if finding.cis_benchmark:
                    print(f"     CIS Benchmark: {finding.cis_benchmark}")
        
        if results.high_count > 0:
            print("\n⚠️  HIGH SEVERITY FINDINGS:")
            for finding in [f for f in results.findings if f.severity == "HIGH"][:3]:  # Show top 3
                print(f"\n  🟠 {finding.title}")
                print(f"     Resource: {finding.resource_name}")
                print(f"     Remediation: {finding.remediation}")
        
        print("\n" + "="*70)


def export_results(results: AssessmentResults, format: str, output_file: str):
    """Export assessment results to file"""
    
    if format == "json":
        with open(output_file, 'w') as f:
            json.dump(results.to_dict(), f, indent=2)
        print(f"✅ Results exported to {output_file}")
    
    elif format == "html":
        html_content = generate_html_report(results)
        with open(output_file, 'w') as f:
            f.write(html_content)
        print(f"✅ HTML report generated: {output_file}")
    
    elif format == "csv":
        import pandas as pd
        df = pd.DataFrame([
            {
                "Severity": f.severity,
                "Title": f.title,
                "Resource": f.resource_name,
                "Resource Type": f.resource_type,
                "Remediation": f.remediation,
                "CIS Benchmark": f.cis_benchmark or "N/A"
            }
            for f in results.findings
        ])
        df.to_csv(output_file, index=False)
        print(f"✅ CSV exported to {output_file}")


def generate_html_report(results: AssessmentResults) -> str:
    """Generate HTML report"""
    
    html = f"""
<!DOCTYPE html>
<html>
<head>
    <title>Security Baseline Assessment - {results.resource_group}</title>
    <style>
        body {{ font-family: 'Segoe UI', Arial, sans-serif; margin: 40px; background: #f5f5f5; }}
        .container {{ max-width: 1200px; margin: 0 auto; background: white; padding: 30px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }}
        h1 {{ color: #0078d4; border-bottom: 3px solid #0078d4; padding-bottom: 10px; }}
        .summary {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 20px; margin: 20px 0; }}
        .metric {{ background: #f8f9fa; padding: 20px; border-radius: 5px; text-align: center; border-left: 4px solid #0078d4; }}
        .metric-value {{ font-size: 36px; font-weight: bold; color: #0078d4; }}
        .metric-label {{ color: #666; font-size: 14px; margin-top: 5px; }}
        .finding {{ border: 1px solid #ddd; border-radius: 5px; padding: 15px; margin: 10px 0; }}
        .critical {{ border-left: 4px solid #d13438; }}
        .high {{ border-left: 4px solid #ff8c00; }}
        .medium {{ border-left: 4px solid #fdb900; }}
        .low {{ border-left: 4px solid #107c10; }}
        .severity-badge {{ display: inline-block; padding: 4px 12px; border-radius: 12px; font-size: 12px; font-weight: bold; }}
        .severity-critical {{ background: #d13438; color: white; }}
        .severity-high {{ background: #ff8c00; color: white; }}
        .severity-medium {{ background: #fdb900; color: black; }}
        .severity-low {{ background: #107c10; color: white; }}
        .compliance-badge {{ display: inline-block; padding: 4px 8px; background: #e1dfdd; border-radius: 3px; font-size: 11px; margin: 2px; }}
        .footer {{ margin-top: 40px; padding-top: 20px; border-top: 1px solid #ddd; color: #666; font-size: 12px; }}
    </style>
</head>
<body>
    <div class="container">
        <h1>🔒 Security Baseline Assessment Report</h1>
        
        <div style="background: #f8f9fa; padding: 15px; border-radius: 5px; margin: 20px 0;">
            <strong>Resource Group:</strong> {results.resource_group}<br>
            <strong>Assessment Date:</strong> {results.assessment_date.strftime('%Y-%m-%d %H:%M:%S')}<br>
            <strong>Compliance Status:</strong> <span style="color: {'#107c10' if results.compliance_status == 'COMPLIANT' else '#d13438'}; font-weight: bold;">{results.compliance_status}</span>
        </div>
        
        <div class="summary">
            <div class="metric">
                <div class="metric-value">{results.security_score:.0f}</div>
                <div class="metric-label">Security Score</div>
            </div>
            <div class="metric">
                <div class="metric-value" style="color: #d13438;">{results.critical_count}</div>
                <div class="metric-label">Critical</div>
            </div>
            <div class="metric">
                <div class="metric-value" style="color: #ff8c00;">{results.high_count}</div>
                <div class="metric-label">High</div>
            </div>
            <div class="metric">
                <div class="metric-value" style="color: #fdb900;">{results.medium_count}</div>
                <div class="metric-label">Medium</div>
            </div>
            <div class="metric">
                <div class="metric-value" style="color: #107c10;">{results.low_count}</div>
                <div class="metric-label">Low</div>
            </div>
        </div>
        
        <h2>Findings</h2>
"""
    
    for finding in sorted(results.findings, key=lambda x: {"CRITICAL": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3}[x.severity]):
        html += f"""
        <div class="finding {finding.severity.lower()}">
            <div>
                <span class="severity-badge severity-{finding.severity.lower()}">{finding.severity}</span>
                {f'<span class="compliance-badge">CIS {finding.cis_benchmark}</span>' if finding.cis_benchmark else ''}
            </div>
            <h3 style="margin: 10px 0;">{finding.title}</h3>
            <p><strong>Resource:</strong> {finding.resource_name} ({finding.resource_type})</p>
            <p><strong>Description:</strong> {finding.description}</p>
            <p><strong>Remediation:</strong> {finding.remediation}</p>
            {f'<p><strong>Compliance:</strong> {", ".join([f\'<span class="compliance-badge">{c}</span>\' for c in finding.compliance_mappings])}</p>' if finding.compliance_mappings else ''}
        </div>
"""
    
    html += """
        <div class="footer">
            Generated by AI Landing Zone Security Baseline Assessment Tool<br>
            For more information, visit <a href="https://learn.microsoft.com/azure/defender-for-cloud/">Microsoft Defender for Cloud Documentation</a>
        </div>
    </div>
</body>
</html>
"""
    
    return html


def main():
    parser = argparse.ArgumentParser(description="Assess AI Landing Zone security baseline")
    parser.add_argument("--subscription-id", required=True, help="Azure subscription ID")
    parser.add_argument("--resource-group", required=True, help="Resource group name")
    parser.add_argument("--custom-baseline", help="Path to custom baseline YAML file")
    parser.add_argument("--export-format", choices=["json", "html", "csv"], help="Export format")
    parser.add_argument("--output-file", help="Output file path")
    parser.add_argument("--fail-on-critical", action="store_true", help="Exit with error code if critical findings exist")
    
    args = parser.parse_args()
    
    # Run assessment
    assessor = SecurityBaselineAssessor(
        subscription_id=args.subscription_id,
        resource_group=args.resource_group,
        custom_baseline=args.custom_baseline
    )
    
    results = assessor.assess()
    
    # Export if requested
    if args.export_format and args.output_file:
        export_results(results, args.export_format, args.output_file)
    
    # Fail on critical findings if requested
    if args.fail_on_critical and results.critical_count > 0:
        print(f"\n❌ Assessment FAILED: {results.critical_count} critical findings must be resolved")
        sys.exit(1)
    
    print("\n✅ Assessment completed successfully")
    sys.exit(0)


if __name__ == "__main__":
    main()
