%{
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

#define DEBUG    0

#define  MAXSYM       100
#define  MAXSYMLEN    20
#define  MAXTSYMLEN   15
#define  MAXTSYMBOL   MAXSYM/2

#define STMTLIST 500

typedef struct nodeType {
    int token;
    int tokenval;
    struct nodeType *son;
    struct nodeType *brother;
} Node;

#define YYSTYPE Node*
    
int tsymbolcnt = 0;
int errorcnt   = 0;

FILE *yyin;
FILE *fp;

extern char symtbl[MAXSYM][MAXSYMLEN];
extern int maxsym;
extern int lineno;

void DFSTree(Node*);
Node * MakeOPTree(int, Node*, Node*);
Node * MakeNode(int, int);
Node * MakeListTree(Node*, Node*);
void codegen(Node*);
void prtcode(int, int);
int new_label(void);
static void emitDiff(Node *, Node *);
static void genRelational(Node *);
static void genForLoop(Node *);
static void emitCompare(Node *);
static Node *MakeForTree(Node *, Node *,
                         Node *, Node *);
static void genWhileLoop(Node *);
static Node *MakeWhileTree(Node *, Node *);
static void emitQuot(Node *, Node *);
static void genMod(Node *);

void    dwgen();
void    assgnstmt(int, int);
void    numassgn(int, int);
void    addstmt(int, int, int);
void    substmt(int, int, int);
int     insertsym(char *);
int     yyerror(char *);

int new_label(void)
{
    static int label = 0;
    return label++;       
}

%}

%token  MAIN ADD SUB MULT DIV GT LT LE GE EQ NE IF ELSE FOR WHILE MOD ASSGN ID NUM STMTEND START END ID2
%left   ADD SUB
%left   MULT DIV MOD


%nonassoc  ELSE
%nonassoc  IF

%%

program:
        functions        
        { if (errorcnt == 0) { codegen($1); dwgen(); } }
    ;

functions:
        functions function
      | function
    ;

function:
        fun_header fun_body    { $$ = $2; }
    ;

fun_header:
        MAIN '(' ')' 
    ;

fun_body:
        '{' dcl_list stmt_list '}'    { $$ = $3; }
    ;

dcl_list:
        dcl_list dcl
      | dcl
    ;

stmt_list:
        stmt_list stmt        { $$ = MakeListTree($1, $2); }
      | stmt                 { $$ = MakeListTree(NULL, $1); }
      | error STMTEND        { errorcnt++; yyerrok; }
    ;

stmt:
        expr_stmt
      | if_stmt
      | while_stmt
      | for_stmt
      | '{' stmt_list '}' 
    ;

expr_stmt:
        logical_expr
      | ID ASSGN expr STMTEND    { $1->token = ID2; $$ = MakeOPTree(ASSGN, $1, $3); }
    ;

expr:
        expr ADD term     { $$ = MakeOPTree(ADD,  $1, $3); }
      | expr SUB term     { $$ = MakeOPTree(SUB,  $1, $3); }
      | expr MULT term    { $$ = MakeOPTree(MULT, $1, $3); }   
      | expr DIV term     { $$ = MakeOPTree(DIV,  $1, $3); }   
      | expr MOD term     { $$ = MakeOPTree(MOD,  $1, $3); }   
      | term
    ;

term:
        ID     
      | NUM    
    ;

logical_expr:
        expr GT expr   { $$ = MakeOPTree(GT, $1, $3); }
      | expr LT expr   { $$ = MakeOPTree(LT, $1, $3); }
      | expr GE expr   { $$ = MakeOPTree(GE, $1, $3); }
      | expr LE expr   { $$ = MakeOPTree(LE, $1, $3); }
      | expr EQ expr   { $$ = MakeOPTree(EQ, $1, $3); }
      | expr NE expr   { $$ = MakeOPTree(NE, $1, $3); }
      ;

if_stmt:
        IF '(' logical_expr ')' stmt
        {  $$ = $3; $3->brother = $5; }
        | IF '(' logical_expr ')' stmt  ELSE stmt
      { $$ = $3; $3->brother = $5; $5->brother = $7; }
      ;

for_stmt :
        FOR '(' opt_init STMTEND  opt_cond STMTEND  opt_incr ')' '{' stmt_list '}'
        { $$ = MakeForTree($3, $5, $7, $10); }
        ;

while_stmt
        : WHILE '(' opt_cond ')' '{' stmt_list '}'
          { $$ = MakeWhileTree($3, $6); }
        ;

assign_expr : ID ASSGN expr        { $1->token = ID2;  $$ = MakeOPTree(ASSGN, $1, $3); } ;

opt_init : assign_expr             { $$ = $1; }   
         | { $$ = NULL; } ;

opt_cond : logical_expr            { $$ = $1; }   
         | { $$ = NULL; } ;

opt_incr : assign_expr             { $$ = $1; }   
         |{ $$ = NULL; } ;

   
dcl:
        /* 선언 부분이 빈 상태 혹은 따로 구현할 것 */
    ;

%%

int main(int argc, char *argv[]) 
{
    printf("\nsample CBU C compiler v3.0\n");
    printf("(C) Copyright by Jae Sung Lee (jasonlee@cbnu.ac.kr), 2025.\n");
    
    if (argc == 2)
        yyin = fopen(argv[1], "r");
    else {
        printf("Usage: cbc3 inputfile\noutput file is 'a.asm'\n");
        return(0);
    }
        
    fp = fopen("a.asm", "w");
    
    yyparse();
    
    fclose(yyin);
    fclose(fp);

    if (errorcnt == 0) {
        printf("Successfully compiled. Assembly code is in 'a.asm'.\n");
    }
}

int yyerror(char *s)
{
    printf("%s (line %d)\n", s, lineno);
    return 0;
}

Node * MakeOPTree(int op, Node* operand1, Node* operand2)
{
    Node * newnode;
    newnode = (Node *) malloc(sizeof(Node));
    newnode->token = op;
    newnode->tokenval = op;
    newnode->son = operand1;
    newnode->brother = NULL;
    operand1->brother = operand2;
    return newnode;
}

Node * MakeNode(int token, int operand)
{
    Node * newnode;
    newnode = (Node *) malloc(sizeof(Node));
    newnode->token = token;
    newnode->tokenval = operand; 
    newnode->son = newnode->brother = NULL;
    return newnode;
}

Node * MakeListTree(Node* operand1, Node* operand2)
{
    Node * newnode;
    Node * node;

    if (operand1 == NULL) {
        newnode = (Node *) malloc(sizeof(Node));
        newnode->token = newnode->tokenval = STMTLIST;
        newnode->son = operand2;
        newnode->brother = NULL;
        return newnode;
    } else {
        node = operand1->son;
        while (node->brother != NULL) node = node->brother;
        node->brother = operand2;
        return operand1;
    }
}

static Node *MakeForTree(Node *init, Node *cond,
                         Node *incr, Node *body)
{
    Node *forNode = MakeNode(FOR, 0);   

    if      (init) forNode->son = init;
    else if (cond) forNode->son = cond;
    else if (incr) forNode->son = incr;
    else            forNode->son = body;  

    /* init → cond */
    if (init) init->brother = cond ? cond : (incr ? incr : body);

    /* cond → incr */
    if (cond) cond->brother = incr ? incr : body;

    /* incr → body */
    if (incr) incr->brother = body;

    return forNode;
}

static void genForLoop(Node *n)
{
    int lblCond = new_label();   
    int lblBody = new_label();   
    int lblEnd  = new_label();   

    Node *init = n->son;                         /* init */
    Node *cond = init ? init->brother : NULL;    /* cond */
    Node *incr = cond ? cond->brother : NULL;    /* incr */
    Node *body = incr ? incr->brother            /* body 찾기 */
                      : (cond ? cond->brother
                               : (init ? init->brother : NULL));

    if (init) {
        Node *bk = init->brother;
        init->brother = NULL;
        DFSTree(init);
        init->brother = bk;
    }

    fprintf(fp, "LABEL  L%d\n", lblCond);

    if (cond) {
        Node *bk = cond->brother;
        cond->brother = NULL;           
        DFSTree(cond);                  

        cond->brother = bk;

        switch (cond->token) {
            case LT: case LE:
                fprintf(fp, "GOMINUS L%d\n", lblBody);
                break;
            case GT: case GE:
                fprintf(fp, "GOPLUS  L%d\n", lblBody);
                break;
            case EQ:
                fprintf(fp, "GOFALSE L%d\n", lblBody);
                break;
            case NE:
                fprintf(fp, "GOTRUE  L%d\n", lblBody);
                break;
        }
        fprintf(fp, "GOTO    L%d\n", lblEnd);
    } else {
        fprintf(fp, "GOTO    L%d\n", lblBody);
    }

    fprintf(fp, "LABEL  L%d\n", lblBody);
    if (body) DFSTree(body);

    if (incr) {
        Node *bk = incr->brother;
        incr->brother = NULL;
        DFSTree(incr);
        incr->brother = bk;
    }

    fprintf(fp, "GOTO    L%d\n", lblCond);
    fprintf(fp, "LABEL  L%d\n", lblEnd);
}

static Node *MakeWhileTree(Node *cond, Node *body)
{
    Node *wNode = MakeNode(WHILE, 0);   

    wNode->son      = cond ? cond : body;
    if (cond) cond->brother = body;

    return wNode;
}

static void genWhileLoop(Node *n)
{
    int lblCond = new_label();  
    int lblBody = new_label();   
    int lblEnd  = new_label();   

    Node *cond = n->son;                     /* cond  (NULL → 무한 루프) */
    Node *body = cond ? cond->brother : NULL;/* body  */

    /* ① 조건 검사 라벨 */
    fprintf(fp, "LABEL  L%d\n", lblCond);

    /* ② 조건 평가 */
    if (cond) {
        Node *bk = cond->brother;
        cond->brother = NULL;
        DFSTree(cond);                       
        cond->brother = bk;

        switch (cond->token) {
            case LT: case LE: fprintf(fp,"GOMINUS L%d\n", lblBody); break; 
            case GT: case GE: fprintf(fp,"GOPLUS  L%d\n", lblBody); break; 
            case EQ:         fprintf(fp,"GOFALSE L%d\n", lblBody); break; 
            case NE:         fprintf(fp,"GOTRUE  L%d\n", lblBody);  break;
            default:         fprintf(fp,"GOTRUE  L%d\n", lblBody);  break;
        }
        fprintf(fp,"GOTO   L%d\n", lblEnd);
    } else {
        fprintf(fp,"GOTO   L%d\n", lblBody);
    }

    /* ⑤ 본문 실행 */
    fprintf(fp, "LABEL  L%d\n", lblBody);
    if (body) DFSTree(body);

    /* ⑥ 다시 조건 검사로 */
    fprintf(fp,"GOTO   L%d\n", lblCond);

    /* ⑦ 루프 종료 */
    fprintf(fp,"LABEL  L%d\n", lblEnd);
}




void codegen(Node * root)
{
    DFSTree(root);
}


void DFSTree(Node *n)
{
    if (!n) return;

    switch (n->token)
    {
        case GT: case GE: case LT: case LE: case EQ: case NE:
            if (n->brother) {          
                genRelational(n);
                return;               
            } else {                   
                emitCompare(n);       
                return;                
            }

        case FOR:                     
            genForLoop(n);
            return;

        case WHILE:
            genWhileLoop(n);
            return;
        case MOD:
            genMod(n);
            return;
    }

    DFSTree(n->son);
    prtcode(n->token, n->tokenval);
    DFSTree(n->brother);
}

static void emitCompare(Node *n)
{
    Node *left  = n->son;
    Node *right = left->brother;

    emitDiff(left, right);

    if (n->token == EQ || n->token == NE) {
        int lblTrue  = new_label();
        int lblMerge = new_label();
        if (n->token == EQ)
            fprintf(fp, "GOFALSE L%d\n", lblTrue); 
        else /* NE */
            fprintf(fp, "GOTRUE  L%d\n", lblTrue);  
        fprintf(fp, "PUSH 0\n");
        fprintf(fp, "GOTO  L%d\n", lblMerge);
        fprintf(fp, "LABEL L%d\n", lblTrue);
        fprintf(fp, "PUSH 1\n");
        fprintf(fp, "LABEL L%d\n", lblMerge);
    }
}


static void emitDiff(Node *left, Node *right)
{
    Node *tmp = left->brother; 
    left->brother = NULL;
    DFSTree(left);              
    left->brother = tmp;
    DFSTree(right);             
    fprintf(fp, "-\n");
}

static void emitQuot(Node *left, Node *right)
{
    Node *tmp = left->brother;
    left->brother = NULL;
    DFSTree(left);          
    left->brother = tmp;
    DFSTree(right);         
    fprintf(fp, "/\n");      
}

static void genRelational(Node *n)
{
    int lblThen = new_label();
    int lblElse = new_label();
    int lblEnd  = new_label();

    Node *left  = n->son;
    Node *right = left->brother;
    Node *thenS = n->brother;   
    Node *elseS = thenS ? thenS->brother : NULL;

    emitDiff(left, right);

    switch (n->token)
    {
        case GT:
            fprintf(fp, "GOPLUS L%d\n", lblThen);      
            break;
        case GE:
            fprintf(fp, "GOFALSE L%d\n", lblThen);   
  	        emitDiff(left, right);
            fprintf(fp, "GOPLUS L%d\n", lblThen);      
            break;
        case LT:
            fprintf(fp, "GOMINUS L%d\n", lblThen);     
            break;
        case LE:
            fprintf(fp, "GOFALSE L%d\n", lblThen);     
      	    emitDiff(left, right);
            fprintf(fp, "GOMINUS L%d\n", lblThen);    
            break;
        case EQ:
            fprintf(fp, "GOFALSE L%d\n", lblThen);     
            break;
        case NE:
            fprintf(fp, "GOTRUE L%d\n",  lblThen);   
            break;
    }

    fprintf(fp,"GOTO   L%d\n", elseS ? lblElse : lblEnd);

    fprintf(fp, "LABEL  L%d\n", lblThen);
    DFSTree(thenS);

    if (elseS) fprintf(fp,"GOTO   L%d\n", lblEnd);


    if (elseS) {
        fprintf(fp,"LABEL  L%d\n", lblElse);
        DFSTree(elseS);
    }

    fprintf(fp,"LABEL  L%d\n", lblEnd);
}

static void genMod(Node *n)
{
    Node *left  = n->son;           /* a */
    Node *right = left->brother;    /* b */

    DFSTree(left);

    emitQuot(left, right);


    fprintf(fp, "*\n");

    fprintf(fp, "-\n");

    return;
}

void prtcode(int token, int val)
{
    switch (token) {
    case ID:
        fprintf(fp, "RVALUE %s\n", symtbl[val]);
        break;
    case ID2:
        fprintf(fp, "LVALUE %s\n", symtbl[val]);
        break;
    case NUM:
        fprintf(fp, "PUSH %d\n", val);
        break;
    case ADD:
        fprintf(fp, "+\n");
        break;
    case SUB:
        fprintf(fp, "-\n");
        break;
    case MULT:
        fprintf(fp, "*\n");   
        break;
    case DIV:
        fprintf(fp, "/\n");   
        break;
    case ASSGN:
        fprintf(fp, ":=\n");
        break;
    case STMTLIST:
    default:
        break;
    };
}

void dwgen()
{
    int i;
    fprintf(fp, "HALT\n");
    fprintf(fp, "$ -- END OF EXECUTION CODE AND START OF VAR DEFINITIONS --\n");

    for (i = 0; i < maxsym; i++) 
        fprintf(fp, "DW %s\n", symtbl[i]);
    fprintf(fp, "END\n");
}
