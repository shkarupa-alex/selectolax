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

# Pattern to split CSS values respecting parentheses and quotes
_CSS_VALUE_SPLIT_PATTERN = re.compile(r'''
    (?:                           # Start of group
        [^\s()"']+                # Non-space, non-paren, non-quote chars
        |
        \([^)]*\)                 # Parenthesized groups (e.g., rgb(), var())
        |
        "[^"]*"                   # Double-quoted strings
        |
        '[^']*'                   # Single-quoted strings
    )+
''', re.VERBOSE)


def _split_css_value(value: str) -> list:
    """Split a CSS value into parts, respecting parentheses and quotes.
    
    For example:
    - "10px 20px" -> ["10px", "20px"]
    - "10px 20px 30px" -> ["10px", "20px", "30px"]
    - "rgb(255, 0, 0) 10px" -> ["rgb(255, 0, 0)", "10px"]
    """
    if not value:
        return []
    return _CSS_VALUE_SPLIT_PATTERN.findall(value.strip())


def _expand_box_shorthand(value: str, prefix: str, suffix: str = '') -> dict:
    """Expand a box model shorthand (padding, margin, border-width, etc.).
    
    Box model shorthands follow the pattern:
    - 1 value:  all four sides
    - 2 values: top/bottom, right/left
    - 3 values: top, right/left, bottom
    - 4 values: top, right, bottom, left
    
    Parameters
    ----------
    value : str
        The shorthand value (e.g., "10px 20px")
    prefix : str
        The property prefix (e.g., "padding", "margin", "border")
    suffix : str
        Optional suffix (e.g., "-width" for border-width)
    
    Returns
    -------
    dict
        Expanded properties with their values
    """
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    # Determine values for each side
    if len(parts) == 1:
        top = right = bottom = left = parts[0]
    elif len(parts) == 2:
        top = bottom = parts[0]
        right = left = parts[1]
    elif len(parts) == 3:
        top = parts[0]
        right = left = parts[1]
        bottom = parts[2]
    else:  # 4 or more values
        top = parts[0]
        right = parts[1]
        bottom = parts[2]
        left = parts[3]
    
    return {
        f'{prefix}-top{suffix}': top,
        f'{prefix}-right{suffix}': right,
        f'{prefix}-bottom{suffix}': bottom,
        f'{prefix}-left{suffix}': left,
    }


def _expand_border_radius(value: str) -> dict:
    """Expand border-radius shorthand.
    
    border-radius can have 1-4 values for corners:
    - 1 value: all corners
    - 2 values: top-left/bottom-right, top-right/bottom-left
    - 3 values: top-left, top-right/bottom-left, bottom-right
    - 4 values: top-left, top-right, bottom-right, bottom-left
    
    Note: This handles the simple case. Complex syntax with "/" for 
    horizontal/vertical radii is preserved as-is.
    """
    if '/' in value:
        # Complex syntax, don't expand
        return {'border-radius': value}
    
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    if len(parts) == 1:
        tl = tr = br = bl = parts[0]
    elif len(parts) == 2:
        tl = br = parts[0]
        tr = bl = parts[1]
    elif len(parts) == 3:
        tl = parts[0]
        tr = bl = parts[1]
        br = parts[2]
    else:
        tl = parts[0]
        tr = parts[1]
        br = parts[2]
        bl = parts[3]
    
    return {
        'border-top-left-radius': tl,
        'border-top-right-radius': tr,
        'border-bottom-right-radius': br,
        'border-bottom-left-radius': bl,
    }


def _expand_gap(value: str) -> dict:
    """Expand gap shorthand to row-gap and column-gap."""
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    if len(parts) == 1:
        return {'row-gap': parts[0], 'column-gap': parts[0]}
    else:
        return {'row-gap': parts[0], 'column-gap': parts[1]}


def _expand_flex(value: str) -> dict:
    """Expand flex shorthand to flex-grow, flex-shrink, flex-basis.
    
    Common patterns:
    - "none" -> 0 0 auto
    - "auto" -> 1 1 auto
    - single number -> that number 1 0
    - two values -> grow shrink
    - three values -> grow shrink basis
    """
    value = value.strip().lower()
    
    if value == 'none':
        return {'flex-grow': '0', 'flex-shrink': '0', 'flex-basis': 'auto'}
    if value == 'auto':
        return {'flex-grow': '1', 'flex-shrink': '1', 'flex-basis': 'auto'}
    if value == 'initial':
        return {'flex-grow': '0', 'flex-shrink': '1', 'flex-basis': 'auto'}
    
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    if len(parts) == 1:
        # Single value: if it's a number, it's flex-grow
        try:
            float(parts[0])
            return {'flex-grow': parts[0], 'flex-shrink': '1', 'flex-basis': '0'}
        except ValueError:
            # It's a basis value
            return {'flex-grow': '1', 'flex-shrink': '1', 'flex-basis': parts[0]}
    elif len(parts) == 2:
        try:
            float(parts[1])
            # Both are numbers: grow and shrink
            return {'flex-grow': parts[0], 'flex-shrink': parts[1], 'flex-basis': '0'}
        except ValueError:
            # Second is basis
            return {'flex-grow': parts[0], 'flex-shrink': '1', 'flex-basis': parts[1]}
    else:
        return {'flex-grow': parts[0], 'flex-shrink': parts[1], 'flex-basis': parts[2]}


def _expand_flex_flow(value: str) -> dict:
    """Expand flex-flow shorthand to flex-direction and flex-wrap."""
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    direction_values = {'row', 'row-reverse', 'column', 'column-reverse'}
    wrap_values = {'nowrap', 'wrap', 'wrap-reverse'}
    
    result = {}
    for part in parts:
        part_lower = part.lower()
        if part_lower in direction_values:
            result['flex-direction'] = part
        elif part_lower in wrap_values:
            result['flex-wrap'] = part
    
    return result


def _expand_outline(value: str) -> dict:
    """Expand outline shorthand to outline-width, outline-style, outline-color.
    
    Values can be in any order. Style is required.
    """
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    style_values = {'none', 'hidden', 'dotted', 'dashed', 'solid', 'double',
                    'groove', 'ridge', 'inset', 'outset', 'auto'}
    width_keywords = {'thin', 'medium', 'thick'}
    
    result = {}
    for part in parts:
        part_lower = part.lower()
        if part_lower in style_values:
            result['outline-style'] = part
        elif part_lower in width_keywords or _VALUE_UNIT_PATTERN.match(part):
            result['outline-width'] = part
        else:
            result['outline-color'] = part
    
    return result


def _expand_list_style(value: str) -> dict:
    """Expand list-style shorthand."""
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    type_values = {'disc', 'circle', 'square', 'decimal', 'decimal-leading-zero',
                   'lower-roman', 'upper-roman', 'lower-greek', 'lower-latin',
                   'upper-latin', 'armenian', 'georgian', 'lower-alpha',
                   'upper-alpha', 'none'}
    position_values = {'inside', 'outside'}
    
    result = {}
    for part in parts:
        part_lower = part.lower()
        if part_lower in type_values:
            result['list-style-type'] = part
        elif part_lower in position_values:
            result['list-style-position'] = part
        elif part.startswith('url(') or part == 'none':
            if 'list-style-type' not in result:
                result['list-style-image'] = part
    
    return result


def _expand_background(value: str) -> dict:
    """Expand background shorthand.
    
    This is a simplified expansion that handles the most common cases:
    - Color values
    - Image URLs
    
    Complex background layers and positions are preserved as-is.
    """
    value_lower = value.strip().lower()
    
    # Check if it's a simple color
    if value_lower in _CSS_COLORS:
        return {'background-color': value}
    
    # Check for hex color
    if value.startswith('#'):
        return {'background-color': value}
    
    # Check for rgb/rgba/hsl/hsla
    if any(value_lower.startswith(f) for f in ('rgb(', 'rgba(', 'hsl(', 'hsla(')):
        return {'background-color': value}
    
    # Check for url() - it's a background-image
    if 'url(' in value_lower:
        # Complex background, keep as-is
        return {'background': value}
    
    # For other complex values, keep the shorthand
    return {'background': value}


def _expand_border(value: str) -> dict:
    """Expand border shorthand to individual properties.
    
    border: width style color
    """
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    style_values = {'none', 'hidden', 'dotted', 'dashed', 'solid', 'double',
                    'groove', 'ridge', 'inset', 'outset'}
    width_keywords = {'thin', 'medium', 'thick'}
    
    width = style = color = None
    
    for part in parts:
        part_lower = part.lower()
        if part_lower in style_values:
            style = part
        elif part_lower in width_keywords or _VALUE_UNIT_PATTERN.match(part):
            width = part
        else:
            color = part
    
    result = {}
    if width:
        for side in ('top', 'right', 'bottom', 'left'):
            result[f'border-{side}-width'] = width
    if style:
        for side in ('top', 'right', 'bottom', 'left'):
            result[f'border-{side}-style'] = style
    if color:
        for side in ('top', 'right', 'bottom', 'left'):
            result[f'border-{side}-color'] = color
    
    return result


def _expand_border_side(value: str, side: str) -> dict:
    """Expand border-top/right/bottom/left shorthand."""
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    style_values = {'none', 'hidden', 'dotted', 'dashed', 'solid', 'double',
                    'groove', 'ridge', 'inset', 'outset'}
    width_keywords = {'thin', 'medium', 'thick'}
    
    width = style = color = None
    
    for part in parts:
        part_lower = part.lower()
        if part_lower in style_values:
            style = part
        elif part_lower in width_keywords or _VALUE_UNIT_PATTERN.match(part):
            width = part
        else:
            color = part
    
    result = {}
    if width:
        result[f'border-{side}-width'] = width
    if style:
        result[f'border-{side}-style'] = style
    if color:
        result[f'border-{side}-color'] = color
    
    return result


def _expand_font(value: str) -> dict:
    """Expand font shorthand.
    
    font: [style] [variant] [weight] [stretch] size[/line-height] family
    
    This is complex; we handle common patterns.
    """
    # System fonts
    system_fonts = {'caption', 'icon', 'menu', 'message-box', 'small-caption', 'status-bar'}
    if value.strip().lower() in system_fonts:
        return {'font': value}
    
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    style_values = {'normal', 'italic', 'oblique'}
    variant_values = {'normal', 'small-caps'}
    weight_values = {'normal', 'bold', 'bolder', 'lighter', 
                     '100', '200', '300', '400', '500', '600', '700', '800', '900'}
    stretch_values = {'normal', 'ultra-condensed', 'extra-condensed', 'condensed',
                      'semi-condensed', 'semi-expanded', 'expanded', 'extra-expanded',
                      'ultra-expanded'}
    
    result = {}
    found_size = False
    i = 0
    
    # Process optional values before size
    while i < len(parts) and not found_size:
        part = parts[i]
        part_lower = part.lower()
        
        # Check if this is the size (has a unit or is a size keyword)
        if '/' in part or _VALUE_UNIT_PATTERN.match(part) or part_lower in (
            'xx-small', 'x-small', 'small', 'medium', 'large', 'x-large', 'xx-large',
            'smaller', 'larger'
        ):
            # This is size[/line-height]
            if '/' in part:
                size_parts = part.split('/', 1)
                result['font-size'] = size_parts[0]
                result['line-height'] = size_parts[1]
            else:
                result['font-size'] = part
            found_size = True
        elif part_lower in style_values and 'font-style' not in result:
            result['font-style'] = part
        elif part_lower in variant_values and 'font-variant' not in result:
            result['font-variant'] = part
        elif part_lower in weight_values and 'font-weight' not in result:
            result['font-weight'] = part
        elif part_lower in stretch_values and 'font-stretch' not in result:
            result['font-stretch'] = part
        
        i += 1
    
    # Rest is font-family
    if i < len(parts):
        result['font-family'] = ' '.join(parts[i:])
    
    return result


def _expand_text_decoration(value: str) -> dict:
    """Expand text-decoration shorthand."""
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    line_values = {'none', 'underline', 'overline', 'line-through', 'blink'}
    style_values = {'solid', 'double', 'dotted', 'dashed', 'wavy'}
    
    result = {}
    for part in parts:
        part_lower = part.lower()
        if part_lower in line_values:
            result['text-decoration-line'] = part
        elif part_lower in style_values:
            result['text-decoration-style'] = part
        else:
            result['text-decoration-color'] = part
    
    return result


def _expand_overflow(value: str) -> dict:
    """Expand overflow shorthand to overflow-x and overflow-y."""
    parts = _split_css_value(value)
    if not parts:
        return {}
    
    if len(parts) == 1:
        return {'overflow-x': parts[0], 'overflow-y': parts[0]}
    else:
        return {'overflow-x': parts[0], 'overflow-y': parts[1]}


def _expand_shorthand_properties(styles: dict) -> dict:
    """Expand all CSS shorthand properties to their longhand forms.
    
    This function takes a dictionary of CSS properties and expands any
    shorthand properties to their individual longhand properties.
    Existing longhand properties take precedence over expanded values.
    
    Parameters
    ----------
    styles : dict
        Dictionary of CSS property names to values
    
    Returns
    -------
    dict
        Dictionary with shorthand properties expanded to longhand
    """
    if not styles:
        return styles
    
    result = {}
    
    # First pass: expand shorthands
    for prop, value in styles.items():
        prop_lower = prop.lower()
        expanded = None
        
        # Box model shorthands
        if prop_lower == 'padding':
            expanded = _expand_box_shorthand(value, 'padding')
        elif prop_lower == 'margin':
            expanded = _expand_box_shorthand(value, 'margin')
        elif prop_lower == 'border-width':
            expanded = _expand_box_shorthand(value, 'border', '-width')
        elif prop_lower == 'border-style':
            expanded = _expand_box_shorthand(value, 'border', '-style')
        elif prop_lower == 'border-color':
            expanded = _expand_box_shorthand(value, 'border', '-color')
        elif prop_lower == 'border-radius':
            expanded = _expand_border_radius(value)
        
        # Border shorthands
        elif prop_lower == 'border':
            expanded = _expand_border(value)
        elif prop_lower == 'border-top':
            expanded = _expand_border_side(value, 'top')
        elif prop_lower == 'border-right':
            expanded = _expand_border_side(value, 'right')
        elif prop_lower == 'border-bottom':
            expanded = _expand_border_side(value, 'bottom')
        elif prop_lower == 'border-left':
            expanded = _expand_border_side(value, 'left')
        
        # Flexbox shorthands
        elif prop_lower == 'flex':
            expanded = _expand_flex(value)
        elif prop_lower == 'flex-flow':
            expanded = _expand_flex_flow(value)
        elif prop_lower == 'gap':
            expanded = _expand_gap(value)
        
        # Other shorthands
        elif prop_lower == 'background':
            expanded = _expand_background(value)
        elif prop_lower == 'font':
            expanded = _expand_font(value)
        elif prop_lower == 'outline':
            expanded = _expand_outline(value)
        elif prop_lower == 'list-style':
            expanded = _expand_list_style(value)
        elif prop_lower == 'text-decoration':
            expanded = _expand_text_decoration(value)
        elif prop_lower == 'overflow':
            expanded = _expand_overflow(value)
        
        if expanded:
            # Add expanded properties (don't overwrite existing longhands)
            for exp_prop, exp_value in expanded.items():
                if exp_prop not in result:
                    result[exp_prop] = exp_value
        else:
            # Keep the original property
            result[prop] = value
    
    # Second pass: original longhand properties override expanded values
    # This is already handled above since we process in order and don't overwrite
    
    return result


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
    """Get raw CSS styles for a node (including inherited), no normalization.
    
    CSS shorthand properties (padding, margin, border, etc.) are expanded
    to their individual longhand properties.
    
    Uses parser-level caching keyed by node memory address for optimal
    performance when accessing styles of multiple nodes sharing ancestors.
    """
    cdef size_t node_id
    cdef size_t parent_id
    cdef dict cache_map
    cdef lxb_dom_node_t *parent_ptr
    
    if node.node == NULL:
        return {}

    if node.node.type != LXB_DOM_NODE_TYPE_ELEMENT:
        return {}

    # Check parser-level cache using node memory address as key
    node_id = <size_t>node.node
    cache_map = node.parser._raw_styles_cache_map
    
    if node_id in cache_map:
        return cache_map[node_id].copy()

    # Initialize CSS on the parser if not already done
    node.parser._init_css()

    # Get own styles and expand shorthands
    result = _expand_shorthand_properties(_get_element_own_styles(node))

    # Build inherited styles by checking parent's cached raw_styles
    # This is efficient because if parent was already computed, we get all
    # inherited properties in one lookup instead of walking the whole tree
    inherited = {}
    parent_ptr = node.node.parent
    
    if parent_ptr != NULL and parent_ptr.type == LXB_DOM_NODE_TYPE_ELEMENT:
        parent_id = <size_t>parent_ptr
        
        if parent_id in cache_map:
            # Parent is cached - extract inherited properties directly
            parent_styles = cache_map[parent_id]
            for prop_name, prop_value in parent_styles.items():
                if prop_name in _INHERITED_PROPERTIES:
                    inherited[prop_name] = prop_value
        else:
            # Parent not cached - recursively compute parent's styles first
            # This builds the cache from the root down
            parent_node = LexborNode()
            parent_node.node = parent_ptr
            parent_node.parser = node.parser
            parent_styles = _get_raw_styles(parent_node)
            for prop_name, prop_value in parent_styles.items():
                if prop_name in _INHERITED_PROPERTIES:
                    inherited[prop_name] = prop_value

    # Merge own styles with inherited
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

    # Cache at parser level
    cache_map[node_id] = final_result.copy()

    return final_result


def _get_eval_styles(LexborNode node):
    """Get normalized/evaluated CSS styles for a node.
    
    Uses parser-level caching keyed by node memory address for optimal
    performance when accessing styles of multiple nodes.
    """
    cdef size_t node_id
    cdef dict cache_map
    
    if node.node == NULL:
        return {}

    if node.node.type != LXB_DOM_NODE_TYPE_ELEMENT:
        return {}

    # Check parser-level cache using node memory address as key
    node_id = <size_t>node.node
    cache_map = node.parser._eval_styles_cache_map
    
    if node_id in cache_map:
        return cache_map[node_id].copy()

    # Get raw styles first (this also uses parser-level caching)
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

    # Cache at parser level
    cache_map[node_id] = normalized_result.copy()

    return normalized_result
