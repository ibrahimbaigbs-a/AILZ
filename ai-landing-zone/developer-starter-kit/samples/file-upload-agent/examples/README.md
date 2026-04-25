# Example Files for File Upload Agent

This directory contains sample files for testing and demonstrating the File Upload Agent's capabilities.

## Sample Files

### 1. sample_invoice.pdf

**Purpose:** Demonstrate invoice analysis with multi-modal AI
**Use Case:** Extract vendor information, invoice numbers, line items, and totals
**Test Command:**

```bash
python agent.py
> upload examples/sample_invoice.pdf
```

**Expected Analysis:**

- Document type: Invoice
- Vendor name extraction
- Invoice number and date identification
- Total amount recognition
- Payment terms extraction

### 2. sample_contract.docx

**Purpose:** Demonstrate contract document analysis
**Use Case:** Extract parties, dates, terms, and key obligations
**Test Command:**

```bash
python agent.py
> upload examples/sample_contract.docx
```

**Expected Analysis:**

- Document type: Contract
- Party identification
- Effective date and term extraction
- Key obligations summary
- Termination clause identification

### 3. architecture_diagram.png

**Purpose:** Demonstrate vision-based diagram analysis
**Use Case:** Analyze Azure architecture diagrams with GPT-4o/5.1 vision
**Test Command:**

```bash
python agent.py
> upload examples/architecture_diagram.png
```

**Expected Analysis:**

- Diagram type: Architecture/Network diagram
- Component identification (VMs, databases, load balancers)
- Data flow analysis
- Security considerations
- Technology stack identification

## Creating Your Own Test Files

### Invoice Template (PDF)

Create a simple invoice with:

- Company letterhead
- Invoice number and date
- Line items with descriptions, quantities, prices
- Subtotal, tax, and total
- Payment terms

### Contract Template (DOCX)

Create a basic contract with:

- Title and parties
- Effective date and term
- Scope of work
- Payment terms
- Signatures section

### Architecture Diagram (PNG)

Create a simple diagram showing:

- Azure resources (VMs, databases, storage)
- Network topology
- Data flows
- Security boundaries

## Testing Workflow

1. **Upload and Analyze:**

   ```bash
   python agent.py
   > upload examples/sample_invoice.pdf
   ```

2. **Search for Documents:**

   ```bash
   > search invoice acme
   ```

3. **List All Files:**

   ```bash
   > list
   ```

4. **Download Files:**
   ```bash
   > download sample_invoice.pdf ./downloads/
   ```

## Notes

- Sample files are intentionally simple to demonstrate functionality
- Replace with real documents for production testing
- Ensure files respect size limits (default: 100 MB)
- Only allowed file types will be accepted (see .env.example)
