function html = sqlHighlightHtml(sql, options)
%SQLHIGHLIGHTHTML SQL を、予約語・関数・文字列・数値・注釈を色分けした HTML（uihtml に渡す1つの文書）にする。
%   html = alignest.sqlHighlightHtml(sql)
%   html = alignest.sqlHighlightHtml(sql, theme="dark", fontSize=16)
%   予約語（SELECT・FROM・WHERE など。大文字・小文字は問わない）は太字の青、よく使う関数（COUNT・CAST など）は紫、
%   '文字列' は赤、数値は茶、注釈（-- から行の終わり、/* … */）は灰色の斜体。"名前"・[名前] の列名はそのまま。
%   theme："light"（既定）・"dark"（暗い背景に合う色）。
arguments
    sql string
    options.theme (1, 1) string {mustBeMember(options.theme, ["light", "dark"])} = "light"
    options.fontSize (1, 1) double {mustBePositive} = 16
end
KEYWORDS = ["SELECT", "FROM", "WHERE", "AND", "OR", "NOT", "IN", "IS", "NULL", "AS", "JOIN", "INNER", "LEFT", ...
    "RIGHT", "FULL", "OUTER", "CROSS", "ON", "GROUP", "BY", "ORDER", "HAVING", "DISTINCT", "TOP", "LIMIT", ...
    "OFFSET", "FETCH", "NEXT", "ROWS", "ROW", "ONLY", "UNION", "ALL", "INTERSECT", "EXCEPT", "MINUS", "CASE", ...
    "WHEN", "THEN", "ELSE", "END", "BETWEEN", "LIKE", "ESCAPE", "EXISTS", "ANY", "SOME", "WITH", "ASC", "DESC", ...
    "OVER", "PARTITION", "INSERT", "INTO", "VALUES", "UPDATE", "SET", "DELETE", "CREATE", "ALTER", "DROP", ...
    "TABLE", "VIEW", "INDEX", "PRIMARY", "KEY", "TRUNCATE", "TRUE", "FALSE", "USING", "NATURAL", "LATERAL", ...
    "RECURSIVE", "FIRST", "LAST", "NULLS", "INTERVAL", "DATE", "TIMESTAMP"];
FUNCTIONS = ["COUNT", "SUM", "AVG", "MIN", "MAX", "CAST", "CONVERT", "COALESCE", "ISNULL", "NVL", "NULLIF", ...
    "ROUND", "ABS", "UPPER", "LOWER", "TRIM", "LTRIM", "RTRIM", "SUBSTRING", "SUBSTR", "LEN", "LENGTH", ...
    "REPLACE", "CONCAT", "DATEADD", "DATEDIFF", "GETDATE", "NOW", "CURRENT_DATE", "CURRENT_TIMESTAMP", ...
    "TO_DATE", "TO_CHAR", "TO_TIMESTAMP", "EXTRACT", "ROW_NUMBER", "RANK", "DENSE_RANK", "LAG", "LEAD", ...
    "STDDEV", "VARIANCE", "MEDIAN", "PERCENTILE_CONT", "FORMAT", "IIF"];
if options.theme == "dark"
    colors = struct("background", "#1e1e1e", "text", "#e8e8e8", "keyword", "#6cb6ff", "function", "#d2a8ff", ...
        "string", "#ff9492", "number", "#f0b072", "comment", "#9da5ae");
else
    colors = struct("background", "#ffffff", "text", "#1f2328", "keyword", "#0550ae", "function", "#8250df", ...
        "string", "#b3261e", "number", "#9a6700", "comment", "#6e7781");
end
if isempty(sql)
    sql = "";
end
sql = strjoin(sql(:), newline);
% 注釈・文字列・"名前"・[名前]・数値・単語（'.' は改行にも合う。閉じていない注釈・文字列は終わりまで）
pattern = ['(?<comment>--[^\n]*|/\*.*?(?:\*/|$))|(?<literal>''(?:[^'']|'''')*''?)|' ...
    '(?<quoted>"[^"]*"?|\[[^\]]*\]?)|(?<number>(?<![A-Za-z_0-9])\d+(?:\.\d+)?)|(?<word>[A-Za-z_][A-Za-z0-9_]*)'];
text = char(sql);
[starts, ends, parts] = regexp(text, pattern, 'start', 'end', 'names');
body = strings(1, 2 * numel(starts) + 1);
position = 1;
for k = 1:numel(starts)
    body(2 * k - 1) = escapeHtml(text(position:starts(k) - 1));
    token = text(starts(k):ends(k));
    kind = "";
    if ~isempty(parts(k).comment)
        kind = "c";
    elseif ~isempty(parts(k).literal)
        kind = "s";
    elseif ~isempty(parts(k).number)
        kind = "n";
    elseif ~isempty(parts(k).word)
        if any(upper(string(token)) == KEYWORDS)
            kind = "k";
        elseif any(upper(string(token)) == FUNCTIONS)
            kind = "f";
        end
    end
    if kind == ""
        body(2 * k) = escapeHtml(token);
    else
        body(2 * k) = "<span class=""" + kind + """>" + escapeHtml(token) + "</span>";
    end
    position = ends(k) + 1;
end
body(end) = escapeHtml(text(position:end));
style = sprintf(['body{margin:0;background:%s;color:%s;font-family:Consolas,Menlo,"Courier New",monospace;' ...
    'font-size:%dpx;}pre{margin:8px;white-space:pre-wrap;word-break:break-all;font-family:inherit;}' ...
    '.k{color:%s;font-weight:bold;}.f{color:%s;}.s{color:%s;}.n{color:%s;}.c{color:%s;font-style:italic;}'], ...
    colors.background, colors.text, round(options.fontSize), colors.keyword, colors.function, colors.string, ...
    colors.number, colors.comment);
html = "<!DOCTYPE html><html><head><meta charset=""utf-8""><style>" + string(style) + "</style></head><body><pre>" + ...
    strjoin(body, "") + "</pre></body></html>";
end

function text = escapeHtml(text)
% HTML で意味を持つ文字を、そのまま見える形にする
text = string(text);
text = replace(text, "&", "&amp;");
text = replace(text, "<", "&lt;");
text = replace(text, ">", "&gt;");
end
