# Style/CSSOM support for Lexbor HTML parser
# This module provides access to computed CSS styles for DOM elements

cimport cython
import re


# CSS properties that are inherited by default
# Reference: https://web.dev/learn/css/inheritance/
_INHERITED_PROPERTIES = frozenset({
    # Text and font properties
    'color',
    'font',
    'font-family',
    'font-size',
    'font-style',
    'font-variant',
    'font-weight',
    'letter-spacing',
    'line-height',
    'text-align',
    'text-indent',
    'text-transform',
    'white-space',
    'word-spacing',
    # List properties
    'list-style',
    'list-style-image',
    'list-style-position',
    'list-style-type',
    # Table properties
    'border-collapse',
    'border-spacing',
    'caption-side',
    'empty-cells',
    # Other
    'cursor',
    'direction',
    'quotes',
    'visibility',
    'orphans',
    'widows',
    # Additional commonly inherited properties
    'azimuth',
    'word-break',
    'word-wrap',
    'overflow-wrap',
    'text-decoration-color',
    'text-shadow',
    'font-feature-settings',
    'font-kerning',
    'font-size-adjust',
    'font-stretch',
    'font-synthesis',
    'font-variant-caps',
    'font-variant-east-asian',
    'font-variant-ligatures',
    'font-variant-numeric',
    'font-variant-position',
    'hanging-punctuation',
    'hyphens',
    'tab-size',
    'text-align-last',
    'text-combine-upright',
    'text-justify',
    'text-orientation',
    'text-underline-position',
    'writing-mode',
})


# Unit conversion to pixels (base: 96 DPI)
# 1in = 96px, 1cm = 96/2.54px, 1mm = 96/25.4px, 1pt = 96/72px, 1pc = 96/6px
_UNIT_TO_PX = {
    'px': 1.0,
    'in': 96.0,
    'cm': 96.0 / 2.54,
    'mm': 96.0 / 25.4,
    'pt': 96.0 / 72.0,
    'pc': 96.0 / 6.0,
}


# Font-weight keyword normalization
_FONT_WEIGHT_KEYWORDS = {
    'normal': 400,
    'bold': 700,
    'lighter': 100,  # Simplified - actual value depends on parent
    'bolder': 900,   # Simplified - actual value depends on parent
    'thin': 100,
    'hairline': 100,
    'extra-light': 200,
    'ultra-light': 200,
    'light': 300,
    'regular': 400,
    'medium': 500,
    'semi-bold': 600,
    'demi-bold': 600,
    'extra-bold': 800,
    'ultra-bold': 800,
    'black': 900,
    'heavy': 900,
}


# CSS named colors to hex
_CSS_COLORS = {
    'aliceblue': '#f0f8ff', 'antiquewhite': '#faebd7', 'aqua': '#00ffff',
    'aquamarine': '#7fffd4', 'azure': '#f0ffff', 'beige': '#f5f5dc',
    'bisque': '#ffe4c4', 'black': '#000000', 'blanchedalmond': '#ffebcd',
    'blue': '#0000ff', 'blueviolet': '#8a2be2', 'brown': '#a52a2a',
    'burlywood': '#deb887', 'cadetblue': '#5f9ea0', 'chartreuse': '#7fff00',
    'chocolate': '#d2691e', 'coral': '#ff7f50', 'cornflowerblue': '#6495ed',
    'cornsilk': '#fff8dc', 'crimson': '#dc143c', 'cyan': '#00ffff',
    'darkblue': '#00008b', 'darkcyan': '#008b8b', 'darkgoldenrod': '#b8860b',
    'darkgray': '#a9a9a9', 'darkgreen': '#006400', 'darkgrey': '#a9a9a9',
    'darkkhaki': '#bdb76b', 'darkmagenta': '#8b008b', 'darkolivegreen': '#556b2f',
    'darkorange': '#ff8c00', 'darkorchid': '#9932cc', 'darkred': '#8b0000',
    'darksalmon': '#e9967a', 'darkseagreen': '#8fbc8f', 'darkslateblue': '#483d8b',
    'darkslategray': '#2f4f4f', 'darkslategrey': '#2f4f4f', 'darkturquoise': '#00ced1',
    'darkviolet': '#9400d3', 'deeppink': '#ff1493', 'deepskyblue': '#00bfff',
    'dimgray': '#696969', 'dimgrey': '#696969', 'dodgerblue': '#1e90ff',
    'firebrick': '#b22222', 'floralwhite': '#fffaf0', 'forestgreen': '#228b22',
    'fuchsia': '#ff00ff', 'gainsboro': '#dcdcdc', 'ghostwhite': '#f8f8ff',
    'gold': '#ffd700', 'goldenrod': '#daa520', 'gray': '#808080',
    'green': '#008000', 'greenyellow': '#adff2f', 'grey': '#808080',
    'honeydew': '#f0fff0', 'hotpink': '#ff69b4', 'indianred': '#cd5c5c',
    'indigo': '#4b0082', 'ivory': '#fffff0', 'khaki': '#f0e68c',
    'lavender': '#e6e6fa', 'lavenderblush': '#fff0f5', 'lawngreen': '#7cfc00',
    'lemonchiffon': '#fffacd', 'lightblue': '#add8e6', 'lightcoral': '#f08080',
    'lightcyan': '#e0ffff', 'lightgoldenrodyellow': '#fafad2', 'lightgray': '#d3d3d3',
    'lightgreen': '#90ee90', 'lightgrey': '#d3d3d3', 'lightpink': '#ffb6c1',
    'lightsalmon': '#ffa07a', 'lightseagreen': '#20b2aa', 'lightskyblue': '#87cefa',
    'lightslategray': '#778899', 'lightslategrey': '#778899', 'lightsteelblue': '#b0c4de',
    'lightyellow': '#ffffe0', 'lime': '#00ff00', 'limegreen': '#32cd32',
    'linen': '#faf0e6', 'magenta': '#ff00ff', 'maroon': '#800000',
    'mediumaquamarine': '#66cdaa', 'mediumblue': '#0000cd', 'mediumorchid': '#ba55d3',
    'mediumpurple': '#9370db', 'mediumseagreen': '#3cb371', 'mediumslateblue': '#7b68ee',
    'mediumspringgreen': '#00fa9a', 'mediumturquoise': '#48d1cc', 'mediumvioletred': '#c71585',
    'midnightblue': '#191970', 'mintcream': '#f5fffa', 'mistyrose': '#ffe4e1',
    'moccasin': '#ffe4b5', 'navajowhite': '#ffdead', 'navy': '#000080',
    'oldlace': '#fdf5e6', 'olive': '#808000', 'olivedrab': '#6b8e23',
    'orange': '#ffa500', 'orangered': '#ff4500', 'orchid': '#da70d6',
    'palegoldenrod': '#eee8aa', 'palegreen': '#98fb98', 'paleturquoise': '#afeeee',
    'palevioletred': '#db7093', 'papayawhip': '#ffefd5', 'peachpuff': '#ffdab9',
    'peru': '#cd853f', 'pink': '#ffc0cb', 'plum': '#dda0dd',
    'powderblue': '#b0e0e6', 'purple': '#800080', 'rebeccapurple': '#663399',
    'red': '#ff0000', 'rosybrown': '#bc8f8f', 'royalblue': '#4169e1',
    'saddlebrown': '#8b4513', 'salmon': '#fa8072', 'sandybrown': '#f4a460',
    'seagreen': '#2e8b57', 'seashell': '#fff5ee', 'sienna': '#a0522d',
    'silver': '#c0c0c0', 'skyblue': '#87ceeb', 'slateblue': '#6a5acd',
    'slategray': '#708090', 'slategrey': '#708090', 'snow': '#fffafa',
    'springgreen': '#00ff7f', 'steelblue': '#4682b4', 'tan': '#d2b48c',
    'teal': '#008080', 'thistle': '#d8bfd8', 'tomato': '#ff6347',
    'turquoise': '#40e0d0', 'violet': '#ee82ee', 'wheat': '#f5deb3',
    'white': '#ffffff', 'whitesmoke': '#f5f5f5', 'yellow': '#ffff00',
    'yellowgreen': '#9acd32', 'transparent': 'transparent', 'currentcolor': 'currentColor',
}


# Regex to parse CSS values with units
_VALUE_UNIT_PATTERN = re.compile(r'^(-?\d+\.?\d*)(px|in|cm|mm|pt|pc|em|rem|%|vh|vw|vmin|vmax|ch|ex)?$', re.IGNORECASE)

# Regex patterns for media query parsing
_MEDIA_QUERY_PATTERN = re.compile(
    r'@media\s*([^{]*)\s*\{',
    re.IGNORECASE
)
_MEDIA_WIDTH_PATTERN = re.compile(
    r'\(\s*(min-width|max-width)\s*:\s*(\d+(?:\.\d+)?)\s*(px|em|rem)?\s*\)',
    re.IGNORECASE
)


def _parse_media_value_to_px(value_str: str, unit: str | None) -> float:
    """Convert a media query value to pixels."""
    value = float(value_str)
    if unit is None or unit.lower() == 'px':
        return value
    unit = unit.lower()
    if unit == 'em' or unit == 'rem':
        return value * 16.0  # Default font size
    return value


def _evaluate_media_condition(condition: str, screen_width: int) -> bool:
    """Evaluate a media query condition against the screen width.
    
    Supports:
    - (min-width: Xpx) - matches if screen_width >= X
    - (max-width: Xpx) - matches if screen_width <= X
    - screen, all - always match
    - print, speech - never match (for screen rendering)
    - Combinations with 'and'
    - 'not' prefix to negate conditions
    - 'only' prefix (ignored, treated as regular query)
    
    Parameters
    ----------
    condition : str
        The media query condition string (e.g., "(min-width: 768px)")
    screen_width : int
        The viewport width in pixels
    
    Returns
    -------
    bool
        True if the condition matches, False otherwise
    """
    condition = condition.strip()
    
    if not condition:
        return True  # Empty condition = matches all
    
    # Handle 'not' prefix
    is_negated = False
    if condition.lower().startswith('not '):
        is_negated = True
        condition = condition[4:].strip()
    
    # Handle 'only' prefix (treated same as without it)
    if condition.lower().startswith('only '):
        condition = condition[5:].strip()
    
    # Check for print/speech media types (never match for screen)
    condition_lower = condition.lower()
    if condition_lower.startswith('print') or condition_lower.startswith('speech'):
        return is_negated  # 'not print' matches, 'print' doesn't
    
    # Handle media type prefixes (screen, all)
    # Remove them as they always match for our screen rendering context
    for media_type in ('screen', 'all'):
        if condition_lower.startswith(media_type):
            condition = condition[len(media_type):].strip()
            if condition.lower().startswith('and '):
                condition = condition[4:].strip()
            break
    
    # If only media type with no conditions, it matches
    if not condition:
        return not is_negated
    
    # Split by 'and' and evaluate each part
    # Note: 'or' is handled by comma-separated media queries at a higher level
    parts = re.split(r'\s+and\s+', condition, flags=re.IGNORECASE)
    
    for part in parts:
        part = part.strip()
        if not part:
            continue
        
        # Try to match width conditions
        match = _MEDIA_WIDTH_PATTERN.search(part)
        if match:
            prop, value_str, unit = match.groups()
            prop = prop.lower()
            px_value = _parse_media_value_to_px(value_str, unit)
            
            if prop == 'min-width':
                if screen_width < px_value:
                    return is_negated  # Condition failed
            elif prop == 'max-width':
                if screen_width > px_value:
                    return is_negated  # Condition failed
        # Unknown conditions are ignored (treated as matching)
    
    return not is_negated


def _find_matching_brace(css: str, start: int) -> int:
    """Find the index of the closing brace matching the opening brace at start.
    
    Handles nested braces properly.
    
    Parameters
    ----------
    css : str
        The CSS string
    start : int
        Index of the opening brace '{'
    
    Returns
    -------
    int
        Index of the matching closing brace '}', or -1 if not found
    """
    depth = 0
    in_string = False
    string_char = None
    i = start
    
    while i < len(css):
        char = css[i]
        
        # Handle string literals
        if char in ('"', "'") and (i == 0 or css[i-1] != '\\'):
            if not in_string:
                in_string = True
                string_char = char
            elif char == string_char:
                in_string = False
                string_char = None
        elif not in_string:
            if char == '{':
                depth += 1
            elif char == '}':
                depth -= 1
                if depth == 0:
                    return i
        i += 1
    
    return -1


def _preprocess_media_queries(css_text: str, screen_width: int) -> str:
    """Preprocess CSS to unwrap matching @media rules.
    
    This function parses @media blocks in CSS and:
    - For media queries that match the given screen_width, extracts and keeps
      the inner CSS rules (unwrapping the @media block)
    - For media queries that don't match, removes the entire @media block
    
    Parameters
    ----------
    css_text : str
        The raw CSS text to preprocess
    screen_width : int
        The viewport width in pixels to evaluate media queries against
    
    Returns
    -------
    str
        The preprocessed CSS with media queries resolved
    
    Examples
    --------
    >>> css = '''
    ...     div { color: blue }
    ...     @media (min-width: 800px) { div { color: red } }
    ... '''
    >>> _preprocess_media_queries(css, 1024)  # screen_width=1024 >= 800
    '\\n    div { color: blue }\\n    div { color: red }\\n'
    >>> _preprocess_media_queries(css, 600)  # screen_width=600 < 800
    '\\n    div { color: blue }\\n    '
    """
    if '@media' not in css_text.lower():
        return css_text
    
    result = []
    pos = 0
    
    while pos < len(css_text):
        # Find next @media
        match = _MEDIA_QUERY_PATTERN.search(css_text, pos)
        
        if not match:
            # No more @media, append rest of CSS
            result.append(css_text[pos:])
            break
        
        # Append CSS before this @media
        result.append(css_text[pos:match.start()])
        
        # Get the media condition
        condition = match.group(1).strip()
        
        # Find the opening brace position
        open_brace_pos = match.end() - 1
        
        # Find the matching closing brace
        close_brace_pos = _find_matching_brace(css_text, open_brace_pos)
        
        if close_brace_pos == -1:
            # Malformed CSS, keep as-is from this point
            result.append(css_text[match.start():])
            break
        
        # Extract the content inside the @media block
        inner_content = css_text[open_brace_pos + 1:close_brace_pos]
        
        # Handle comma-separated media queries (OR logic)
        conditions = [c.strip() for c in condition.split(',')]
        matches = any(_evaluate_media_condition(c, screen_width) for c in conditions)
        
        if matches:
            # Media query matches - include the inner content
            # Recursively process in case of nested @media
            processed_inner = _preprocess_media_queries(inner_content, screen_width)
            result.append(processed_inner)
        # If doesn't match, we just skip the entire @media block
        
        pos = close_brace_pos + 1
    
    return ''.join(result)


def _normalize_size_value(value, base_font_size=16.0, viewport_width=1024):
    """Normalize a size value to pixels."""
    if not value:
        return value
    
    value = value.strip().lower()
    
    match = _VALUE_UNIT_PATTERN.match(value)
    if not match:
        return value
    
    num_str, unit = match.groups()
    try:
        num = float(num_str)
    except ValueError:
        return value
    
    if unit is None or unit == 'px':
        return num
    
    unit = unit.lower()
    
    # Absolute units
    if unit in _UNIT_TO_PX:
        return round(num * _UNIT_TO_PX[unit], 2)
    
    # Relative units
    if unit == 'em' or unit == 'rem':
        return round(num * base_font_size, 2)
    
    if unit == '%':
        return value  # Context dependent
    
    if unit == 'vw':
        return round(num * viewport_width / 100, 2)
    
    if unit == 'vh':
        viewport_height = viewport_width * 9 / 16  # Assume 16:9
        return round(num * viewport_height / 100, 2)
    
    if unit == 'vmin':
        viewport_height = viewport_width * 9 / 16
        return round(num * min(viewport_width, viewport_height) / 100, 2)
    
    if unit == 'vmax':
        viewport_height = viewport_width * 9 / 16
        return round(num * max(viewport_width, viewport_height) / 100, 2)
    
    if unit == 'ch':
        return round(num * base_font_size * 0.5, 2)
    
    if unit == 'ex':
        return round(num * base_font_size * 0.5, 2)
    
    return value


def _normalize_font_weight(value):
    """Normalize font-weight value to numeric."""
    if not value:
        return value
    
    value_lower = value.strip().lower()
    
    if value_lower in _FONT_WEIGHT_KEYWORDS:
        return _FONT_WEIGHT_KEYWORDS[value_lower]
    
    try:
        return int(float(value))
    except ValueError:
        return value


def _normalize_color(value):
    """Normalize color value to hex."""
    if not value:
        return value
    
    value_lower = value.strip().lower()
    
    if value_lower in _CSS_COLORS:
        return _CSS_COLORS[value_lower]
    
    return value


def _normalize_value(prop_name, prop_value, viewport_width=1024, base_font_size=16.0):
    """Normalize a CSS property value based on property type."""
    if not prop_value:
        return prop_value
    
    color_props = {'color', 'background', 'background-color', 'border-color',
                   'border-top-color', 'border-right-color', 'border-bottom-color',
                   'border-left-color', 'outline-color', 'text-decoration-color',
                   'fill', 'stroke'}
    
    if prop_name in color_props:
        return _normalize_color(prop_value)
    
    if prop_name == 'font-weight':
        return _normalize_font_weight(prop_value)
    
    size_props = {'width', 'height', 'min-width', 'min-height', 'max-width', 'max-height',
                  'margin', 'margin-top', 'margin-right', 'margin-bottom', 'margin-left',
                  'padding', 'padding-top', 'padding-right', 'padding-bottom', 'padding-left',
                  'top', 'right', 'bottom', 'left', 'font-size', 'line-height',
                  'border-width', 'border-top-width', 'border-right-width',
                  'border-bottom-width', 'border-left-width', 'border-radius',
                  'gap', 'row-gap', 'column-gap', 'letter-spacing', 'word-spacing',
                  'text-indent', 'outline-width'}
    
    if prop_name in size_props:
        return _normalize_size_value(prop_value, base_font_size, viewport_width)
    
    return prop_value


cdef dict _get_element_own_styles(LexborNode node):
    """Get styles directly applied to an element (not inherited)."""
    cdef lxb_status_t status
    cdef lexbor_str_t *lxb_str
    cdef lxb_dom_element_t *element
    cdef lxb_dom_attr_t *style_attr
    cdef const lxb_char_t *style_value
    cdef size_t style_len

    if node.node == NULL:
        return {}

    if node.node.type != LXB_DOM_NODE_TYPE_ELEMENT:
        return {}

    element = <lxb_dom_element_t *>node.node

    status = lxb_dom_element_style_attach_exists(element)

    style_attr = lxb_dom_element_attr_by_name(element, <lxb_char_t*>b"style", 5)
    if style_attr != NULL:
        style_value = lxb_dom_attr_value_noi(style_attr, &style_len)
        if style_value != NULL and style_len > 0:
            lxb_dom_element_style_parse(element, style_value, style_len)

    lxb_str = lexbor_str_create()
    if lxb_str == NULL:
        return {}

    status = lxb_dom_element_style_serialize_str(element, lxb_str, LXB_DOM_ELEMENT_STYLE_OPT_UNDEF)

    if status != LXB_STATUS_OK or lxb_str.data == NULL:
        lexbor_str_destroy(lxb_str, node.node.owner_document.text, True)
        return {}

    try:
        styles_str = (<bytes>lxb_str.data[:lxb_str.length]).decode(_ENCODING)
    except:
        lexbor_str_destroy(lxb_str, node.node.owner_document.text, True)
        return {}

    lexbor_str_destroy(lxb_str, node.node.owner_document.text, True)

    result = {}
    if not styles_str:
        return result

    for declaration in styles_str.split(';'):
        declaration = declaration.strip()
        if not declaration:
            continue

        colon_idx = declaration.find(':')
        if colon_idx == -1:
            continue

        prop_name = declaration[:colon_idx].strip()
        prop_value = declaration[colon_idx + 1:].strip()

        if prop_value.endswith('!important'):
            prop_value = prop_value[:-10].strip()

        if prop_name and prop_value:
            result[prop_name] = prop_value

    return result


def _get_raw_styles(LexborNode node):
    """Get raw CSS styles for a node (including inherited), no normalization."""
    if node.node == NULL:
        return {}

    if node.node.type != LXB_DOM_NODE_TYPE_ELEMENT:
        return {}

    # Check cache
    if node._raw_styles_cache is not None:
        return node._raw_styles_cache.copy()

    # Initialize CSS on the parser if not already done
    node.parser._init_css()

    # Collect ancestors
    cdef list ancestors = []
    cdef lxb_dom_node_t *current = node.node.parent
    
    while current != NULL and current.type == LXB_DOM_NODE_TYPE_ELEMENT:
        ancestor_node = LexborNode()
        ancestor_node.node = current
        ancestor_node.parser = node.parser
        ancestors.append(ancestor_node)
        current = current.parent

    # Get own styles
    result = _get_element_own_styles(node)

    # Build inherited styles
    inherited = {}
    for ancestor in reversed(ancestors):
        ancestor_styles = _get_element_own_styles(ancestor)
        for prop_name, prop_value in ancestor_styles.items():
            if prop_name in _INHERITED_PROPERTIES:
                inherited[prop_name] = prop_value

    # Merge
    final_result = {}
    for prop_name, prop_value in result.items():
        if prop_value == 'inherit':
            if prop_name in inherited:
                final_result[prop_name] = inherited[prop_name]
        else:
            final_result[prop_name] = prop_value

    for prop_name, prop_value in inherited.items():
        if prop_name not in final_result:
            final_result[prop_name] = prop_value

    # Cache
    node._raw_styles_cache = final_result.copy()

    return final_result


def _get_eval_styles(LexborNode node):
    """Get normalized/evaluated CSS styles for a node."""
    if node.node == NULL:
        return {}

    if node.node.type != LXB_DOM_NODE_TYPE_ELEMENT:
        return {}

    # Check cache
    if node._eval_styles_cache is not None:
        return node._eval_styles_cache.copy()

    # Get raw styles first
    raw_styles = _get_raw_styles(node)
    
    # Get viewport width from parser
    viewport_width = node.parser._screen_size

    # Get base font-size for em calculations
    base_font_size = 16.0
    font_size_val = raw_styles.get('font-size')
    if font_size_val:
        normalized_fs = _normalize_size_value(font_size_val, 16.0, viewport_width)
        if isinstance(normalized_fs, (int, float)):
            base_font_size = float(normalized_fs)
    
    # Normalize all values
    normalized_result = {}
    for prop_name, prop_value in raw_styles.items():
        normalized_result[prop_name] = _normalize_value(
            prop_name, prop_value, viewport_width, base_font_size
        )

    # Cache
    node._eval_styles_cache = normalized_result.copy()

    return normalized_result
