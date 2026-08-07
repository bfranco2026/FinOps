-- Funcao: cost.fn_ExtractResourceGroup
-- Extrai o Resource Group de um ResourceId (ARM path):
--   /subscriptions/{sub}/resourceGroups/{RG}/providers/...
CREATE OR ALTER FUNCTION cost.fn_ExtractResourceGroup(@ResourceId NVARCHAR(1024))
RETURNS NVARCHAR(256)
AS
BEGIN
    DECLARE @rg NVARCHAR(256) = NULL;
    DECLARE @marker NVARCHAR(20) = N'/resourceGroups/';
    DECLARE @pos INT = CHARINDEX(@marker, @ResourceId COLLATE Latin1_General_CI_AS);
    IF @pos > 0
    BEGIN
        DECLARE @rest NVARCHAR(1024) = SUBSTRING(@ResourceId, @pos + LEN(@marker), 1024);
        DECLARE @slash INT = CHARINDEX('/', @rest);
        SET @rg = CASE WHEN @slash > 0 THEN LEFT(@rest, @slash - 1) ELSE @rest END;
    END
    RETURN @rg;
END
