CREATE TABLE TB_CLIENTE (
    ID_CLIENTE      NUMBER,
    NOME            VARCHAR2(255),
    EMAIL           VARCHAR2(50),
    CEP             NUMBER(8),
    LOGRADOURO      VARCHAR2(255),
    BAIRRO          VARCHAR2(255),
    CIDADE          VARCHAR2(255),
    UF              VARCHAR2(2),
    ATIVO           NUMBER(1),
    DT_CRIACAO      DATE,
    DT_ATUALIZACAO  DATE
)
/

ALTER TABLE TB_CLIENTE ADD CONSTRAINT PK_CLIENTE PRIMARY KEY (ID_CLIENTE)
/
ALTER TABLE TB_CLIENTE ADD CONSTRAINT UK_EMAIL_CLIENTE UNIQUE(EMAIL)
/
ALTER TABLE TB_CLIENTE ADD CONSTRAINT CK_UF_CLIENTE CHECK (UF IN ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'))
/
ALTER TABLE TB_CLIENTE MODIFY (NOME VARCHAR2(255) NOT NULL)
/

CREATE SEQUENCE ID_CLIENTE_SEQ START WITH 1 INCREMENT BY 1 NOCACHE GLOBAL
/

CREATE OR REPLACE TRIGGER TRG_CLIENTE_BI 
  BEFORE INSERT ON TB_CLIENTE
  FOR EACH ROW
BEGIN
    -- Preenche a chave primária com o próximo valor da sequence
    BEGIN
        SELECT id_cliente_seq.NEXTVAL
          INTO :NEW.ID_CLIENTE
          FROM dual;
    END;
    -- Preenche a data de criação do registro
    BEGIN
        SELECT SYSTIMESTAMP
          INTO :NEW.DT_CRIACAO
          FROM dual;
    END;
    -- Se o campo NOME não for informado no INSERT, exibe erro amigável
    IF :NEW.NOME IS NULL THEN
        RAISE_APPLICATION_ERROR(-20002,'É obrigatório informar o nome do cliente');
    END IF;
    -- Se o campo EMAIL não for um endereço válido, exibe erro amigável
    IF :NEW.EMAIL IS NOT NULL AND PKG_CLIENTE.FN_VALIDAR_EMAIL(:NEW.EMAIL) = 0 THEN
        RAISE_APPLICATION_ERROR(-20004,'O endereço de e-mail informado é inválido');
    END IF;
    -- Se o campo ATIVO não for informado no INSERT, preenche com valor padrão (1)
    IF :NEW.ATIVO IS NULL THEN
        :NEW.ATIVO := 1;
    END IF;
    -- Garante que data de atualização seja NULL ao criar o registro
    :NEW.DT_ATUALIZACAO := NULL;

EXCEPTION
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20001,'Erro inesperado em TRG_CLIENTE_BI: '||SQLERRM);
END TRG_CLIENTE_BI;
/

CREATE OR REPLACE PACKAGE PKG_CLIENTE 
IS
    FUNCTION  FN_VALIDAR_EMAIL    (P_EMAIL  IN     VARCHAR2) RETURN NUMBER;
 
    FUNCTION  FN_NORMALIZAR_CEP   (P_CEP    IN     VARCHAR2) RETURN VARCHAR2;

    FUNCTION  FN_CADASTRAR_CLIENTE(P_NOME   IN     VARCHAR2,
                                   P_EMAIL  IN     VARCHAR2,
                                   P_CEP    IN     VARCHAR2,
                                   P_RUA    IN     VARCHAR2,
                                   P_BAIRRO IN     VARCHAR2,
                                   P_CIDADE IN     VARCHAR2,
                                   P_UF     IN     VARCHAR2,
                                   P_ATIVO  IN     NUMBER)   RETURN NUMBER;

    PROCEDURE PRC_EDITAR_CLIENTE  (P_ID     IN     NUMBER,
                                   P_NOME   IN     VARCHAR2,
                                   P_EMAIL  IN     VARCHAR2,
                                   P_CEP    IN     VARCHAR2,
                                   P_RUA    IN     VARCHAR2,
                                   P_BAIRRO IN     VARCHAR2,
                                   P_CIDADE IN     VARCHAR2,
                                   P_UF     IN     VARCHAR2,
                                   P_ATIVO  IN     NUMBER);
    
    PROCEDURE PRC_DELETAR_CLIENTE (P_ID     IN     NUMBER);
    
    PROCEDURE PRC_LISTAR_CLIENTES (P_RC     IN OUT SYS_REFCURSOR,
                                   P_NOME   IN     VARCHAR2,
                                   P_EMAIL  IN     VARCHAR2);
END;
/

CREATE OR REPLACE PACKAGE BODY PKG_CLIENTE
IS
    FUNCTION  FN_VALIDAR_EMAIL    (P_EMAIL  IN VARCHAR2)
        RETURN NUMBER
    IS
    BEGIN
        IF REGEXP_LIKE(P_EMAIL,'[[:alpha:]].*@.*[[:alpha:]].*\..*[[:alpha:]]') THEN
            RETURN 1;
        ELSE
            RETURN 0;
        END IF;
    END FN_VALIDAR_EMAIL;


    FUNCTION  FN_NORMALIZAR_CEP   (P_CEP    IN VARCHAR2)
        RETURN VARCHAR2
    IS
        V_CEP NUMBER(8);
    BEGIN
        V_CEP := TO_NUMBER(TRIM(TRANSLATE(P_CEP,'0@.-,:/\','0')));

        RETURN TO_CHAR(V_CEP,'fm00000000');
    EXCEPTION
        WHEN INVALID_NUMBER THEN
            RAISE_APPLICATION_ERROR(-20004,'CEP informado ('||P_CEP||') inválido.');
    END FN_NORMALIZAR_CEP;

    FUNCTION  FN_CADASTRAR_CLIENTE(P_NOME   IN     VARCHAR2,
                                   P_EMAIL  IN     VARCHAR2,
                                   P_CEP    IN     VARCHAR2,
                                   P_RUA    IN     VARCHAR2,
                                   P_BAIRRO IN     VARCHAR2,
                                   P_CIDADE IN     VARCHAR2,
                                   P_UF     IN     VARCHAR2,
                                   P_ATIVO  IN     NUMBER) 
        RETURN NUMBER
    IS
        RET NUMBER;
    BEGIN
        IF P_NOME IS NULL THEN
            RAISE_APPLICATION_ERROR(-20002,'É obrigatório informar o nome do cliente');
        END IF;
        IF P_EMAIL IS NOT NULL AND FN_VALIDAR_EMAIL(P_EMAIL) = 0 THEN
            RAISE_APPLICATION_ERROR(-20004,'O endereço de e-mail informado é inválido');
        END IF;
        IF P_UF IS NOT NULL AND P_UF NOT IN ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO') THEN 
            RAISE_APPLICATION_ERROR(-20005,'A unidade federativa informada é invãlida');
        END IF;
        INSERT INTO TB_CLIENTE (
            NOME,
            EMAIL,
            CEP,
            LOGRADOURO,
            BAIRRO,
            CIDADE,
            UF,
            ATIVO
        ) VALUES (
            P_NOME,
            P_EMAIL,
            P_CEP,
            P_RUA,
            P_BAIRRO,
            P_CIDADE,
            P_UF,
            P_ATIVO
        ) RETURNING ID_CLIENTE INTO RET;

        RETURN RET;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20001,'Erro inesperado em PKG_CLIENTE.FN_CADASTRAR_CLIENTE: '||SQLERRM);
    END FN_CADASTRAR_CLIENTE;

    PROCEDURE PRC_EDITAR_CLIENTE  (P_ID     IN     NUMBER,
                                   P_NOME   IN     VARCHAR2,
                                   P_EMAIL  IN     VARCHAR2,
                                   P_CEP    IN     VARCHAR2,
                                   P_RUA    IN     VARCHAR2,
                                   P_BAIRRO IN     VARCHAR2,
                                   P_CIDADE IN     VARCHAR2,
                                   P_UF     IN     VARCHAR2,
                                   P_ATIVO  IN     NUMBER)
    IS
    BEGIN
        IF P_NOME IS NULL THEN
            RAISE_APPLICATION_ERROR(-20002,'É obrigatório informar o nome do cliente');
        END IF;
        IF P_EMAIL IS NOT NULL AND FN_VALIDAR_EMAIL(P_EMAIL) = 0 THEN
            RAISE_APPLICATION_ERROR(-20004,'O endereço de e-mail informado é inválido');
        END IF;
        IF P_UF IS NOT NULL AND P_UF NOT IN ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO') THEN 
            RAISE_APPLICATION_ERROR(-20005,'A unidade federativa informada é invãlida');
        END IF;
        UPDATE TB_CLIENTE SET
            NOME           = P_NOME,
            EMAIL          = P_EMAIL,
            CEP            = P_CEP,
            LOGRADOURO     = P_RUA,
            BAIRRO         = P_BAIRRO,
            CIDADE         = P_CIDADE,
            UF             = P_UF,
            ATIVO          = P_ATIVO,
            DT_ATUALIZACAO = SYSTIMESTAMP
        WHERE ID_CLIENTE = P_ID;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20001,'Erro inesperado em PKG_CLIENTE.PRC_EDITAR_CLIENTE: '||SQLERRM);
    END PRC_EDITAR_CLIENTE;

    PROCEDURE PRC_DELETAR_CLIENTE (P_ID     IN NUMBER)
    IS
        V_CNT PLS_INTEGER;
    BEGIN
        SELECT COUNT(1)
          INTO V_CNT
          FROM TB_CLIENTE
         WHERE ID_CLIENTE = P_ID;

        IF V_CNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Cliente com o ID informado ('||P_ID||') não existe.');
        ELSE
            DELETE TB_CLIENTE WHERE ID_CLIENTE = P_ID;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20001,'Erro inesperado em PKG_CLIENTE.PRC_DELETAR_CLIENTE: '||SQLERRM);
    END PRC_DELETAR_CLIENTE;


    PROCEDURE PRC_LISTAR_CLIENTES (P_RC     IN OUT SYS_REFCURSOR,
                                   P_NOME   IN     VARCHAR2,
                                   P_EMAIL  IN     VARCHAR2)
    IS
        V_SQL VARCHAR2(2000);
    BEGIN
        V_SQL := 'SELECT ID_CLIENTE, NOME, EMAIL, PKG_CLIENTE.FN_NORMALIZAR_CEP(CEP) AS CEP, '
              ||        'LOGRADOURO, BAIRRO, CIDADE, UF, ATIVO, DT_CRIACAO, DT_ATUALIZACAO '
              || 'FROM TB_CLIENTE WHERE 1=1';
        IF P_EMAIL IS NOT NULL THEN
            V_SQL := V_SQL || ' AND UPPER(EMAIL) = '''||UPPER(P_EMAIL)||'''';
        END IF;
        IF P_NOME IS NOT NULL THEN
            V_SQL := V_SQL || ' AND UPPER(NOME) LIKE ''%'||UPPER(P_NOME)||'%''';
        END IF;

        OPEN P_RC FOR V_SQL;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20001,'Erro inesperado em PKG_CLIENTE.PRC_LISTAR_CLIENTES: '||SQLERRM);
    END PRC_LISTAR_CLIENTES;

END;
/