const fs = require('fs');
const { Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, ImageRun, AlignmentType, BorderStyle, WidthType, ShadingType, PageBreak, VerticalAlign, HeightRule } = require('docx');
const W = 10546, F = 'Arial';
const line = { style: BorderStyle.SINGLE, size: 4, color: '333333' };
const borders = { top: line, bottom: line, left: line, right: line };
const none = { style: BorderStyle.NONE, size: 0, color: 'FFFFFF' };
const noBorders = { top: none, bottom: none, left: none, right: none };
const run = (t, o = {}) => new TextRun({ text: t, font: F, size: 20, ...o });
const para = (children, o = {}) => new Paragraph({ children: Array.isArray(children) ? children : [run(children)], spacing: { before: 0, after: 0 }, ...o });
const cell = (children, w, o = {}) => new TableCell({ width: { size: w, type: WidthType.DXA }, borders, margins: { top: 40, bottom: 40, left: 110, right: 110 }, verticalAlign: VerticalAlign.CENTER, columnSpan: o.span, shading: o.shade ? { fill: o.shade, type: ShadingType.CLEAR, color: 'auto' } : undefined,
  children: (Array.isArray(children) ? children : [children]).map(c => typeof c === 'string' ? para(c === '' ? [] : [run(c, o.bold ? { bold: true } : {})]) : c) });
const lab = (t, w) => cell(t, w, { shade: 'F3F4FA', bold: true });
const val = (t, w, o) => cell(t || '', w, o);
const row = (cells, h = 440) => new TableRow({ height: { value: h, rule: HeightRule.ATLEAST }, children: cells, cantSplit: true });
const box = '\u2610 ';
const opts = (...a) => a.map(x => box + x).join('     ');
const tbl = (widths, rows) => new Table({ width: { size: W, type: WidthType.DXA }, columnWidths: widths, rows });
const secH = t => new Paragraph({ keepNext: true, spacing: { before: 160, after: 0 }, shading: { fill: 'E4E7F4', type: ShadingType.CLEAR, color: 'auto' }, border: { top: line, left: line, right: line }, indent: { left: 0 }, children: [run(t.toUpperCase(), { bold: true, size: 21 })] });
const two = [2500, 8046], four = [2500, 2900, 1800, 3346];
const r2 = (l, v = '', h) => row([lab(l, two[0]), val(v, two[1])], h);
const r4 = (l1, l2, h) => row([lab(l1, four[0]), val('', four[1]), lab(l2, four[2]), val('', four[3])], h);
const span3 = (l, v) => row([lab(l, 2500), val(v, 8046)]);

const logo = fs.readFileSync('/home/claude/imca-placement-portal/assets/logo.png');
const head = new Table({ width: { size: W, type: WidthType.DXA }, columnWidths: [1500, 9046], rows: [new TableRow({ children: [
  new TableCell({ width: { size: 1500, type: WidthType.DXA }, borders: noBorders, verticalAlign: VerticalAlign.CENTER, children: [para([new ImageRun({ type: 'png', data: logo, transformation: { width: 70, height: 70 }, altText: { title: 'LJ University logo', description: 'LJ University logo', name: 'logo' } })], { alignment: AlignmentType.CENTER })] }),
  new TableCell({ width: { size: 9046, type: WidthType.DXA }, borders: noBorders, verticalAlign: VerticalAlign.CENTER, children: [
    para([run('LJ UNIVERSITY', { bold: true, size: 40 })], { alignment: AlignmentType.CENTER }),
    para([run('Institute of Computer Applications (IMScIT / IMCA)', { size: 24 })], { alignment: AlignmentType.CENTER }),
    para([run('IIPC - Training and Placement Cell', { size: 24 })], { alignment: AlignmentType.CENTER })] })] })] });
const rule = new Paragraph({ spacing: { before: 60, after: 120 }, border: { bottom: { style: BorderStyle.SINGLE, size: 12, color: '111111', space: 1 } }, children: [] });

const declItems = [
  'The company, the internship and all documents I have submitted are genuine and the details above are correct. I understand that false, misleading or manipulated documents may lead to cancellation of OJT approval and further action under university regulations.',
  'I allow the IIPC Cell to contact the company (HR / manager) to verify the internship.',
  'I understand that I remain in my current batch until the IIPC Cell verifies and approves my internship, and that the final decision rests with the IIPC Cell.',
  'I understand that moving from the Regular Batch to the OJT Batch is permitted only with approval, and that a transition from the OJT Batch back to the Regular Batch is not permitted.',
  'If approved, I will attend the OJT sessions (ordinarily Saturdays and Sundays, and any online or additional sessions announced), follow the attendance arrangements, appear for the prescribed OJT assessments, and keep the IIPC Cell informed of any change or difficulty in my internship.'];
const sigRow = (labels, top = 700) => new Table({ width: { size: W, type: WidthType.DXA }, columnWidths: labels.map(() => Math.floor(W / labels.length)), rows: [new TableRow({ children: labels.map(l => new TableCell({ width: { size: Math.floor(W / labels.length), type: WidthType.DXA }, borders: { top: line, bottom: none, left: none, right: none }, margins: { top: 60, left: 100, right: 100 }, children: [para([run(l, { size: 19 })], { alignment: AlignmentType.CENTER })] })) })] });
const gap = (n = 500) => new Paragraph({ spacing: { before: n, after: 0 }, children: [] });

const content = [
  head, rule,
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 60, after: 80 }, children: [run('INTERNSHIP / ON-JOB TRAINING (OJT) APPLICATION FORM', { bold: true, size: 27 })] }),
  new Paragraph({ spacing: { after: 40 }, tabStops: [{ type: 'right', position: W }], children: [run('Application window: ____ / ____ / ______  to  ____ / ____ / ______'), run('\tDate of submission: ____ / ____ / ________')] }),

  secH('A. Student details'),
  tbl(four, [row([lab('Name of student', 2500), cell('', 8046, { span: 3 })]), r4('Roll No.', 'Division'), row([lab('Enrolment Number', 2500), cell('', 8046, { span: 3 })]), r4('Contact No.', 'Email')]),

  secH('B. Company details'),
  tbl(four, [
    row([lab('Company name', 2500), cell('', 8046, { span: 3 })]), row([lab('Company website', 2500), cell('', 8046, { span: 3 })]), row([lab('Address (city and state)', 2500), cell('', 8046, { span: 3 })]),
    row([lab('Type of company', 2500), cell(opts('Product', 'Service', 'Startup', 'Government') + '     ' + box + 'Other: __________', 8046, { span: 3 })]),
    row([lab('HR / Manager name', 2500), cell('', 8046, { span: 3 })]), r4('HR email (company email)', 'HR phone'),
    row([lab('Company LinkedIn page', 2500), cell('', 8046, { span: 3 })]), row([lab('CIN / GST No. (if known)', 2500), cell('', 8046, { span: 3 })])]),

  secH('C. Internship details'),
  tbl(four, [
    row([lab('Role / profile', 2500), cell('', 8046, { span: 3 })]), row([lab('Technology / domain', 2500), cell('', 8046, { span: 3 })]),
    row([lab('Work mode', 2500), cell(opts('On-site', 'Remote', 'Hybrid'), 8046, { span: 3 })]), row([lab('Work location', 2500), cell('', 8046, { span: 3 })]),
    row([lab('Start date', 2500), val('   ___ / ___ / ______', 2900), lab('End date / duration', 1800), val('', 3346)]),
    row([lab('Working days and hours', 2500), cell('e.g. Mon to Fri, 10:00 to 18:00', 8046, { span: 3 })]),
    row([lab('Stipend', 2500), cell(box + 'Unpaid     ' + box + 'Paid: Rs. ______________ per month', 8046, { span: 3 })]),
    row([lab('Full-time offer after internship', 2500), cell(opts('Yes', 'No', 'Not known'), 8046, { span: 3 })])]),
  new Paragraph({ spacing: { before: 60, after: 0 }, children: [run('Attach a photocopy of the offer letter. An offer letter alone does not guarantee approval or batch transition. The IIPC Cell verifies the company and the internship before any decision.', { size: 17, color: '444444' })] }),

  new Paragraph({ children: [new PageBreak()] }),
  secH('D. Documents attached'),
  tbl([600, 9946],
    ['Offer letter (photocopy) - compulsory', 'Joining letter (if issued)', 'Company ID card / visiting card of HR (copy)', 'Printout of HR confirmation email (if available)', 'Other: ______________________________________________'].map((t, i) =>
      row([cell(box.trim(), 600), cell(i === 0 ? [para([run('Offer letter (photocopy) '), run('- compulsory', { bold: true })])] : t, 9946)], 400))),

  secH('E. Student declaration'),
  new Table({ width: { size: W, type: WidthType.DXA }, columnWidths: [W], rows: [new TableRow({ children: [new TableCell({ width: { size: W, type: WidthType.DXA }, borders, margins: { top: 80, bottom: 80, left: 140, right: 140 }, children: [
    para([run('I declare that:', { size: 19 })], { spacing: { after: 40 } }),
    ...declItems.map((t, i) => new Paragraph({ spacing: { after: 40 }, indent: { left: 340, hanging: 340 }, children: [run((i + 1) + '.  ' + t, { size: 19 })] }))] })] })] }),
  gap(560), sigRow(['Signature of student', 'Name in block letters', 'Date']),

  new Paragraph({ keepNext: true, alignment: AlignmentType.CENTER, spacing: { before: 280, after: 0 }, shading: { fill: 'D9DCEC', type: ShadingType.CLEAR, color: 'auto' }, border: { top: { style: BorderStyle.SINGLE, size: 12, color: '111111' }, left: { style: BorderStyle.SINGLE, size: 12, color: '111111' }, right: { style: BorderStyle.SINGLE, size: 12, color: '111111' } }, children: [run('FOR IIPC OFFICE USE ONLY', { bold: true, size: 21 })] }),
  tbl([600, 6300, 3646],
    ['Offer letter appears genuine', 'Company found online and website matches', box + 'HR confirmed by:   ' + box + 'call   ' + box + 'email', 'Role, dates and stipend match the offer letter', 'Student is available on Saturdays / Sundays for OJT sessions'].map((t, i) =>
      row([cell(i === 2 ? '' : box.trim(), 600), cell(t, 6300), cell(['Checked by: ____________', 'Date: ____ / ____ / ______', 'Date: ____ / ____ / ______', '', ''][i], 3646)], 380))),
  tbl([2500, 8046], [
    row([lab('Decision', 2500), cell(opts('Approved', 'Rejected', 'Resubmit in next window'), 8046)]),
    row([lab('Remarks', 2500), cell('', 8046)], 900),
    row([lab('Batch changed to OJT on', 2500), cell('____ / ____ / ______        Entered in portal: ' + box + 'Yes', 8046)])]),
  gap(600), sigRow(['IIPC Faculty Coordinator', 'Director, Training and Placement - Mr. Manish Gaharwar']),
  new Paragraph({ spacing: { before: 200, after: 0 }, border: { top: { style: BorderStyle.SINGLE, size: 4, color: '999999', space: 4 } }, children: [run('Submit this signed form with a photocopy of your offer letter to the IIPC Cell within the announced application window. For queries contact the Director of Training and Placement, Mr. Manish Gaharwar, or the IIPC Faculty Coordinators: Ms. Vishwa Desai, Mr. Ajamali Saiyad, Mr. Atik Sama, Mr. Rushabh Malvaniya.', { size: 17, color: '333333' })] }),
];
const doc = new Document({ creator: 'LJ University IIPC', title: 'Internship / OJT Application Form', styles: { default: { document: { run: { font: F, size: 20 } } } },
  sections: [{ properties: { page: { size: { width: 11906, height: 16838 }, margin: { top: 620, bottom: 620, left: 680, right: 680 } } }, children: content }] });
Packer.toBuffer(doc).then(b => fs.writeFileSync('form.docx', b));
