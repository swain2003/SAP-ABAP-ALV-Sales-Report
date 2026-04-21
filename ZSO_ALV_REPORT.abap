*&---------------------------------------------------------------------*
*& Program     : ZSO_ALV_REPORT
*& Title       : Custom Sales Order ALV Report
*& Author      : Anubhaba Swain | Roll No: 2306105
*& University  : KIIT University | SAP ABAP Capstone Project
*& Module      : SD - Sales & Distribution
*& ALV Type    : REUSE_ALV_GRID_DISPLAY
*& Tables      : VBAK, VBAP, KNA1, VBUK
*& Created     : April 21, 2026
*& Description : Displays Sales Order header, item, customer and status
*&               data in an interactive ALV grid with traffic lights,
*&               subtotals, drill-down navigation and layout variants.
*&---------------------------------------------------------------------*
REPORT zso_alv_report
  LINE-SIZE 255
  NO STANDARD PAGE HEADING
  MESSAGE-ID zsd.

*&---------------------------------------------------------------------*
*& TYPE POOLS
*&---------------------------------------------------------------------*
TYPE-POOLS: slis.   " ALV Global Types

*&---------------------------------------------------------------------*
*& CONSTANTS
*&---------------------------------------------------------------------*
CONSTANTS:
  gc_program    TYPE sy-repid VALUE 'ZSO_ALV_REPORT',
  gc_light_g    TYPE c        VALUE '1',   " Green  - Open / Complete
  gc_light_y    TYPE c        VALUE '2',   " Yellow - In Process
  gc_light_r    TYPE c        VALUE '3',   " Red    - Blocked
  gc_va03       TYPE tcode    VALUE 'VA03',
  gc_vbeln_pid  TYPE memorypid VALUE 'AUN'. " Parameter ID for VBELN

*&---------------------------------------------------------------------*
*& STRUCTURES & INTERNAL TABLES
*&---------------------------------------------------------------------*
* Output structure combining all required fields
TYPES: BEGIN OF ty_output,
  vbeln    TYPE vbak-vbeln,    " Sales Order Number
  posnr    TYPE vbap-posnr,    " Item Number
  erdat    TYPE vbak-erdat,    " Creation Date
  auart    TYPE vbak-auart,    " Sales Document Type
  vkorg    TYPE vbak-vkorg,    " Sales Organisation
  vtweg    TYPE vbak-vtweg,    " Distribution Channel
  spart    TYPE vbak-spart,    " Division
  kunnr    TYPE vbak-kunnr,    " Sold-To Party Number
  name1    TYPE kna1-name1,    " Customer Name
  matnr    TYPE vbap-matnr,    " Material Number
  arktx    TYPE vbap-arktx,    " Short Text
  kwmeng   TYPE vbap-kwmeng,   " Order Quantity
  meins    TYPE vbap-meins,    " Base Unit of Measure
  netpr    TYPE vbap-netpr,    " Net Price
  netwr    TYPE vbap-netwr,    " Net Value
  waerk    TYPE vbak-waerk,    " Document Currency
  gbsta    TYPE vbuk-gbsta,    " Overall Processing Status
  wbstk    TYPE vbuk-wbstk,    " Delivery Status
  fkstk    TYPE vbuk-fkstk,    " Billing Status
  light    TYPE c,             " Traffic Light: 1=Green 2=Yellow 3=Red
END OF ty_output.

* Working tables
DATA: gt_output   TYPE STANDARD TABLE OF ty_output,
      gt_vbak     TYPE STANDARD TABLE OF vbak,
      gt_vbap     TYPE STANDARD TABLE OF vbap,
      gt_kna1     TYPE STANDARD TABLE OF kna1,
      gt_vbuk     TYPE STANDARD TABLE OF vbuk.

* ALV control structures
DATA: gt_fieldcat  TYPE slis_t_fieldcat_alv,
      gs_layout    TYPE slis_layout_alv,
      gt_sort      TYPE slis_t_sortinfo_alv,
      gs_variant   TYPE disvariant.

* Field symbol for efficient internal table processing
FIELD-SYMBOLS: <fs_output> TYPE ty_output,
               <fs_vbak>   TYPE vbak,
               <fs_vbap>   TYPE vbap,
               <fs_kna1>   TYPE kna1,
               <fs_vbuk>   TYPE vbuk.

* Auxiliary variables
DATA: gv_rec_count TYPE i,        " Total record count
      gv_title     TYPE string.   " Report title for TOP_OF_PAGE

*&---------------------------------------------------------------------*
*& SELECTION SCREEN
*&---------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE TEXT-001.

  " Sales Organisation
  SELECT-OPTIONS: s_vkorg FOR vbak-vkorg.

  " Customer (Sold-To Party)
  SELECT-OPTIONS: s_kunnr FOR vbak-kunnr.

  " Creation Date Range (default: last 90 days)
  SELECT-OPTIONS: s_erdat FOR vbak-erdat OBLIGATORY.

  " Sales Document Type
  SELECT-OPTIONS: s_auart FOR vbak-auart.

  " Overall Processing Status
  SELECT-OPTIONS: s_gbsta FOR vbuk-gbsta.

SELECTION-SCREEN END OF BLOCK b1.

SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE TEXT-002.

  " Maximum number of records to fetch
  PARAMETERS: p_maxrec TYPE i DEFAULT 5000.

  " ALV Layout Variant
  PARAMETERS: p_vari   TYPE disvariant-variant.

SELECTION-SCREEN END OF BLOCK b2.

*&---------------------------------------------------------------------*
*& INITIALIZATION
*&---------------------------------------------------------------------*
INITIALIZATION.
  PERFORM initialization.

*&---------------------------------------------------------------------*
*& AT SELECTION SCREEN ON VALUE-REQUEST (F4 help for variant)
*&---------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_vari.
  PERFORM f4_variant.

*&---------------------------------------------------------------------*
*& START OF SELECTION
*&---------------------------------------------------------------------*
START-OF-SELECTION.
  PERFORM fetch_data.
  PERFORM process_data.
  PERFORM display_alv.

*&---------------------------------------------------------------------*
*& TOP OF PAGE
*&---------------------------------------------------------------------*
TOP-OF-PAGE DURING LINE-SELECTION.
  " Handled via ALV callback - not standard TOP-OF-PAGE event

*&======================================================================*
*  FORM ROUTINES
*======================================================================*

*&---------------------------------------------------------------------*
*& Form: INITIALIZATION
*& Sets default values on the selection screen (last 90 days)
*&---------------------------------------------------------------------*
FORM initialization.

  DATA: lv_low  TYPE sy-datum,
        lv_high TYPE sy-datum.

  " Default date range: today minus 90 days to today
  lv_high = sy-datum.
  lv_low  = sy-datum - 90.

  s_erdat-sign   = 'I'.
  s_erdat-option = 'BT'.
  s_erdat-low    = lv_low.
  s_erdat-high   = lv_high.
  APPEND s_erdat.

  " Default max records
  p_maxrec = 5000.

  " Build title for TOP_OF_PAGE
  gv_title = 'Custom Sales Order ALV Report | ZSO_ALV_REPORT'.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: F4_VARIANT
*& Provides F4 help for layout variant selection
*&---------------------------------------------------------------------*
FORM f4_variant.

  DATA: ls_variant TYPE disvariant.

  ls_variant-report  = gc_program.
  ls_variant-variant = p_vari.

  CALL FUNCTION 'REUSE_ALV_VARIANT_F4'
    EXPORTING
      is_variant         = ls_variant
      i_save             = 'A'   " Allow saving for all users
    IMPORTING
      es_variant         = ls_variant
    EXCEPTIONS
      not_found          = 1
      program_error      = 2
      OTHERS             = 3.

  IF sy-subrc = 0.
    p_vari = ls_variant-variant.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: FETCH_DATA
*& Fetches data from VBAK, KNA1, VBAP, VBUK using efficient joins
*&---------------------------------------------------------------------*
FORM fetch_data.

  " ---------------------------------------------------------------
  " Step 1: Fetch Sales Order Header (VBAK) joined with
  "         Customer Master (KNA1) for customer name
  " ---------------------------------------------------------------
  SELECT vbak~vbeln
         vbak~erdat
         vbak~auart
         vbak~vkorg
         vbak~vtweg
         vbak~spart
         vbak~kunnr
         vbak~waerk
         kna1~name1
    INTO CORRESPONDING FIELDS OF TABLE gt_vbak
    UP TO p_maxrec ROWS
    FROM vbak
    INNER JOIN kna1
      ON kna1~kunnr = vbak~kunnr
   WHERE vbak~vkorg IN s_vkorg
     AND vbak~kunnr IN s_kunnr
     AND vbak~erdat IN s_erdat
     AND vbak~auart IN s_auart.

  IF gt_vbak IS INITIAL.
    MESSAGE s000(zsd) WITH 'No Sales Orders found for the selection criteria.'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  " Sort VBAK by primary key for BINARY SEARCH
  SORT gt_vbak BY vbeln.

  " ---------------------------------------------------------------
  " Step 2: Fetch Sales Order Items (VBAP)
  " ---------------------------------------------------------------
  SELECT *
    INTO TABLE gt_vbap
    FROM vbap
    FOR ALL ENTRIES IN gt_vbak
   WHERE vbeln = gt_vbak-vbeln.

  " Sort VBAP by vbeln + posnr for BINARY SEARCH
  SORT gt_vbap BY vbeln posnr.

  " ---------------------------------------------------------------
  " Step 3: Fetch Overall Status (VBUK)
  " ---------------------------------------------------------------
  SELECT *
    INTO TABLE gt_vbuk
    FROM vbuk
    FOR ALL ENTRIES IN gt_vbak
   WHERE vbeln = gt_vbak-vbeln.

  " Filter by Overall Status selection if provided
  IF s_gbsta IS NOT INITIAL.
    DELETE gt_vbuk WHERE NOT gbsta IN s_gbsta.
  ENDIF.

  " Sort VBUK by vbeln for BINARY SEARCH
  SORT gt_vbuk BY vbeln.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: PROCESS_DATA
*& Combines fetched data into output table and assigns traffic lights
*&---------------------------------------------------------------------*
FORM process_data.

  DATA: ls_output TYPE ty_output.

  " Loop over all Sales Order Items as the primary driver
  LOOP AT gt_vbap ASSIGNING <fs_vbap>.

    CLEAR ls_output.

    " --- Populate item-level fields ---
    ls_output-vbeln  = <fs_vbap>-vbeln.
    ls_output-posnr  = <fs_vbap>-posnr.
    ls_output-matnr  = <fs_vbap>-matnr.
    ls_output-arktx  = <fs_vbap>-arktx.
    ls_output-kwmeng = <fs_vbap>-kwmeng.
    ls_output-meins  = <fs_vbap>-meins.
    ls_output-netpr  = <fs_vbap>-netpr.
    ls_output-netwr  = <fs_vbap>-netwr.

    " --- Enrich with Header data via BINARY SEARCH ---
    READ TABLE gt_vbak ASSIGNING <fs_vbak>
      WITH KEY vbeln = <fs_vbap>-vbeln
      BINARY SEARCH.

    IF sy-subrc = 0.
      ls_output-erdat = <fs_vbak>-erdat.
      ls_output-auart = <fs_vbak>-auart.
      ls_output-vkorg = <fs_vbak>-vkorg.
      ls_output-vtweg = <fs_vbak>-vtweg.
      ls_output-spart = <fs_vbak>-spart.
      ls_output-kunnr = <fs_vbak>-kunnr.
      ls_output-name1 = <fs_vbak>-name1.
      ls_output-waerk = <fs_vbak>-waerk.
    ELSE.
      " Skip item if header not found (data integrity check)
      CONTINUE.
    ENDIF.

    " --- Enrich with Status data via BINARY SEARCH ---
    READ TABLE gt_vbuk ASSIGNING <fs_vbuk>
      WITH KEY vbeln = <fs_vbap>-vbeln
      BINARY SEARCH.

    IF sy-subrc = 0.
      ls_output-gbsta = <fs_vbuk>-gbsta.
      ls_output-wbstk = <fs_vbuk>-wbstk.
      ls_output-fkstk = <fs_vbuk>-fkstk.
    ENDIF.

    " --- Assign Traffic Light based on Overall Status (GBSTA) ---
    " GBSTA values: ' '=Not Relevant, 'A'=Not Yet Started / Open,
    "               'B'=Partially Processed, 'C'=Fully Processed
    "               (custom blocked status handled via 'D' or UVALL)
    CASE ls_output-gbsta.
      WHEN 'C' OR ' ' OR 'A'.
        " Green: Complete or Open (no issues)
        ls_output-light = gc_light_g.
      WHEN 'B'.
        " Yellow: Partially processed / In Process
        ls_output-light = gc_light_y.
      WHEN 'D'.
        " Red: Blocked
        ls_output-light = gc_light_r.
      WHEN OTHERS.
        " Default: Yellow for any undefined status
        ls_output-light = gc_light_y.
    ENDCASE.

    APPEND ls_output TO gt_output.

  ENDLOOP.

  " Count total records for display in TOP_OF_PAGE
  DESCRIBE TABLE gt_output LINES gv_rec_count.

  " Handle empty result after processing
  IF gt_output IS INITIAL.
    MESSAGE s000(zsd) WITH 'No data to display after applying status filter.'.
    LEAVE LIST-PROCESSING.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: DISPLAY_ALV
*& Builds ALV controls and calls REUSE_ALV_GRID_DISPLAY
*&---------------------------------------------------------------------*
FORM display_alv.

  " Build all ALV control structures
  PERFORM build_fieldcat.
  PERFORM build_layout.
  PERFORM build_sort.

  " Set variant structure
  gs_variant-report  = gc_program.
  gs_variant-variant = p_vari.

  " Call the ALV Grid display function module
  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY'
    EXPORTING
      i_callback_program       = gc_program
      i_callback_top_of_page   = 'TOP_OF_PAGE'        " Header callback
      i_callback_user_command  = 'USER_COMMAND'        " Double-click callback
      i_grid_title             = gv_title
      is_layout                = gs_layout
      it_fieldcat              = gt_fieldcat
      it_sort                  = gt_sort
      is_variant               = gs_variant
      i_save                   = 'A'                   " Variant save mode: All
      i_default                = 'X'
    TABLES
      t_outtab                 = gt_output
    EXCEPTIONS
      program_error            = 1
      OTHERS                   = 2.

  IF sy-subrc <> 0.
    MESSAGE e000(zsd) WITH 'ALV Display Error. Check function module call.'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: BUILD_FIELDCAT
*& Defines field catalog for ALV columns using DEFINE macro
*&---------------------------------------------------------------------*
FORM build_fieldcat.

  DATA: ls_fcat TYPE slis_fieldcat_alv.

  " DEFINE macro for compact field catalog population
  DEFINE add_field.
    CLEAR ls_fcat.
    ls_fcat-fieldname   = &1.  " Internal field name
    ls_fcat-seltext_l   = &2.  " Long column header
    ls_fcat-seltext_m   = &3.  " Medium column header
    ls_fcat-seltext_s   = &4.  " Short column header
    ls_fcat-col_pos     = &5.  " Column position
    ls_fcat-outputlen   = &6.  " Column output width
    ls_fcat-just        = &7.  " Justification: L/R/C
    ls_fcat-do_sum      = &8.  " Subtotal flag: 'X' or ' '
    ls_fcat-no_zero     = &9.  " Suppress zeros: 'X' or ' '
    ls_fcat-hotspot     = &10. " Hotspot (clickable): 'X' or ' '
    APPEND ls_fcat TO gt_fieldcat.
  END-OF-DEFINITION.

  " Traffic Light column (special: icon field mapped via layout)
  CLEAR ls_fcat.
  ls_fcat-fieldname   = 'LIGHT'.
  ls_fcat-seltext_l   = 'Status'.
  ls_fcat-seltext_m   = 'Status'.
  ls_fcat-seltext_s   = 'St'.
  ls_fcat-col_pos     = 1.
  ls_fcat-outputlen   = 6.
  ls_fcat-just        = 'C'.
  APPEND ls_fcat TO gt_fieldcat.

  " Sales Order Number - configured as HOTSPOT for single-click drill-down
  "                    Field    Long Header            Med Header   Short  Pos Len  Just  Sum   NoZero  Hotspot
  add_field 'VBELN'   'Sales Order'                   'Sal.Order'  'SO'   2   10   'L'   ' '   ' '     'X'.
  add_field 'POSNR'   'Item'                          'Item'       'Itm'  3   6    'R'   ' '   ' '     ' '.
  add_field 'ERDAT'   'Created On'                    'Created'    'Date' 4   10   'L'   ' '   ' '     ' '.
  add_field 'AUART'   'Document Type'                 'Doc.Type'   'Typ'  5   6    'L'   ' '   ' '     ' '.
  add_field 'VKORG'   'Sales Organisation'            'Sales Org'  'Org'  6   6    'L'   ' '   ' '     ' '.
  add_field 'VTWEG'   'Distribution Channel'          'Dist.Chnl'  'DCh'  7   4    'L'   ' '   ' '     ' '.
  add_field 'SPART'   'Division'                      'Division'   'Div'  8   4    'L'   ' '   ' '     ' '.
  add_field 'KUNNR'   'Customer Number'               'Customer'   'Cust' 9   10   'L'   ' '   ' '     ' '.
  add_field 'NAME1'   'Customer Name'                 'Name'       'Nm'   10  30   'L'   ' '   ' '     ' '.
  add_field 'MATNR'   'Material Number'               'Material'   'Mat'  11  18   'L'   ' '   ' '     ' '.
  add_field 'ARKTX'   'Material Description'          'Desc.'      'Dsc'  12  30   'L'   ' '   ' '     ' '.
  add_field 'KWMENG'  'Order Quantity'                'Qty'        'Qty'  13  13   'R'   ' '   'X'     ' '.
  add_field 'MEINS'   'Unit of Measure'               'UoM'        'UoM'  14  4    'L'   ' '   ' '     ' '.
  add_field 'NETPR'   'Net Price'                     'Price'      'Prc'  15  14   'R'   ' '   'X'     ' '.

  " NETWR - Net Value: SUM activated for Grand Total and Subtotals
  add_field 'NETWR'   'Net Value'                     'Net Value'  'Val'  16  16   'R'   'X'   'X'     ' '.

  add_field 'WAERK'   'Currency'                      'Curr'       'Cur'  17  5    'L'   ' '   ' '     ' '.
  add_field 'GBSTA'   'Overall Status'                'Overall'    'Sta'  18  6    'C'   ' '   ' '     ' '.
  add_field 'WBSTK'   'Delivery Status'               'Delivery'   'Del'  19  6    'C'   ' '   ' '     ' '.
  add_field 'FKSTK'   'Billing Status'                'Billing'    'Bil'  20  6    'C'   ' '   ' '     ' '.

  " Set currency reference field for NETWR and NETPR
  LOOP AT gt_fieldcat INTO ls_fcat.
    IF ls_fcat-fieldname = 'NETWR' OR ls_fcat-fieldname = 'NETPR'.
      ls_fcat-cfieldname = 'WAERK'.   " Currency key field reference
      MODIFY gt_fieldcat FROM ls_fcat.
    ENDIF.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: BUILD_LAYOUT
*& Configures ALV layout settings including traffic light column
*&---------------------------------------------------------------------*
FORM build_layout.

  " Map the LIGHT field as the traffic light indicator column
  gs_layout-info_fieldname    = 'LIGHT'.    " Field driving the traffic light icon

  " Zebra-striped rows for readability
  gs_layout-zebra             = 'X'.

  " Enable column totals (Grand Total row at the bottom)
  gs_layout-grand_total_text  = 'Grand Total'.

  " Display column headers with medium-length labels
  gs_layout-colwidth_optimize = 'X'.        " Auto-optimise column widths

  " Cell selection mode: single row selection
  gs_layout-sel_mode          = 'D'.        " Single-row selection

  " Show row count in toolbar
  gs_layout-totals_text       = 'Grand Total'.

  " Report header is handled via i_callback_top_of_page
  gs_layout-no_hline          = ' '.        " Show horizontal lines

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: BUILD_SORT
*& Defines sort criteria with subtotals by VKORG and KUNNR
*&---------------------------------------------------------------------*
FORM build_sort.

  DATA: ls_sort TYPE slis_sortinfo_alv.

  " --- Sort 1: Sales Organisation (VKORG) with subtotal ---
  CLEAR ls_sort.
  ls_sort-fieldname = 'VKORG'.
  ls_sort-spos      = 1.          " Sort position
  ls_sort-up        = 'X'.        " Ascending
  ls_sort-subtot    = 'X'.        " Subtotal break per Sales Org
  APPEND ls_sort TO gt_sort.

  " --- Sort 2: Customer (KUNNR) with subtotal ---
  CLEAR ls_sort.
  ls_sort-fieldname = 'KUNNR'.
  ls_sort-spos      = 2.
  ls_sort-up        = 'X'.
  ls_sort-subtot    = 'X'.        " Subtotal break per Customer
  APPEND ls_sort TO gt_sort.

  " --- Sort 3: Sales Order Number (VBELN) ---
  CLEAR ls_sort.
  ls_sort-fieldname = 'VBELN'.
  ls_sort-spos      = 3.
  ls_sort-up        = 'X'.
  APPEND ls_sort TO gt_sort.

  " --- Sort 4: Item Number (POSNR) ---
  CLEAR ls_sort.
  ls_sort-fieldname = 'POSNR'.
  ls_sort-spos      = 4.
  ls_sort-up        = 'X'.
  APPEND ls_sort TO gt_sort.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: TOP_OF_PAGE  (ALV Callback)
*& Renders the report header at the top of every ALV page
*&---------------------------------------------------------------------*
FORM top_of_page.                                           "#EC CALLED

  DATA: lt_header  TYPE slis_t_listheader,
        ls_header  TYPE slis_listheader,
        lv_date    TYPE char10,
        lv_time    TYPE char08,
        lv_text    TYPE char100.

  " ---------------------------------------------------------------
  " Line 1 - Report Title (type 'H' = Header / Bold)
  " ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'H'.
  ls_header-info = 'Custom Sales Order ALV Report'.
  APPEND ls_header TO lt_header.

  " ---------------------------------------------------------------
  " Line 2 - Programme Info (type 'S' = Selection text)
  " ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Program : '.
  ls_header-info = gc_program.
  APPEND ls_header TO lt_header.

  " ---------------------------------------------------------------
  " Line 3 - Executed By / Run Date + Time
  " ---------------------------------------------------------------
  WRITE sy-datum TO lv_date.
  WRITE sy-uzeit TO lv_time.
  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Run By  : '.
  CONCATENATE sy-uname ' on ' lv_date ' at ' lv_time
    INTO ls_header-info SEPARATED BY space.
  APPEND ls_header TO lt_header.

  " ---------------------------------------------------------------
  " Line 4 - Total Records Displayed
  " ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Records : '.
  lv_text = gv_rec_count.
  CONDENSE lv_text.
  ls_header-info = lv_text.
  APPEND ls_header TO lt_header.

  " ---------------------------------------------------------------
  " Line 5 - Selection Criteria Summary
  " ---------------------------------------------------------------
  CLEAR ls_header.
  ls_header-typ  = 'S'.
  ls_header-key  = 'Date    : '.
  CONCATENATE s_erdat-low ' to ' s_erdat-high
    INTO ls_header-info SEPARATED BY space.
  APPEND ls_header TO lt_header.

  " ---------------------------------------------------------------
  " Render the header using standard ALV header function module
  " ---------------------------------------------------------------
  CALL FUNCTION 'REUSE_ALV_COMMENTARY_WRITE'
    EXPORTING
      it_list_commentary = lt_header
      i_logo             = 'ENJOYSAP_LOGO'.  " SAP standard logo (optional)

ENDFORM.

*&---------------------------------------------------------------------*
*& Form: USER_COMMAND  (ALV Callback)
*& Handles user interactions: double-click and hotspot click on VBELN
*& navigates to VA03 (Display Sales Order)
*&---------------------------------------------------------------------*
FORM user_command USING r_ucomm    TYPE sy-ucomm
                        rs_selfield TYPE slis_selfield.   "#EC CALLED

  DATA: lv_vbeln TYPE vbak-vbeln.

  " React to double-click (&IC1) or hotspot click on any cell
  CASE r_ucomm.

    WHEN '&IC1'.   " Standard ALV double-click / hotspot command

      " Retrieve the clicked row from the output table using index
      READ TABLE gt_output INDEX rs_selfield-tabindex
        ASSIGNING <fs_output>.

      IF sy-subrc = 0 AND <fs_output>-vbeln IS NOT INITIAL.

        lv_vbeln = <fs_output>-vbeln.

        " Set SAP Memory Parameter ID for Sales Order Number
        " so VA03 automatically pre-fills the document number
        SET PARAMETER ID gc_vbeln_pid FIELD lv_vbeln.

        " Navigate to VA03 - Display Sales Order
        " MODE 'E' = use existing session without confirmation popup
        CALL TRANSACTION gc_va03
          WITH AUTHORITY-CHECK
          AND SKIP FIRST SCREEN.

      ENDIF.

  ENDCASE.

ENDFORM.

*&---------------------------------------------------------------------*
*& End of Program: ZSO_ALV_REPORT
*&---------------------------------------------------------------------*
