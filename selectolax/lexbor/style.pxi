# Style/CSSOM support for Lexbor HTML parser
# This module provides access to computed CSS styles for DOM elements

cimport cython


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


cdef dict _get_element_own_styles(LexborNode node):
    """Get styles directly applied to an element (not inherited).
    
    This is an internal helper that returns only styles declared on the element itself
    through stylesheets or inline style attribute.
    """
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

    # Attach all matching styles from stylesheets to this element
    status = lxb_dom_element_style_attach_exists(element)
    # We continue even if status is not OK - there might still be inline styles

    # Check for inline style attribute and parse it
    style_attr = lxb_dom_element_attr_by_name(element, <lxb_char_t*>b"style", 5)
    if style_attr != NULL:
        style_value = lxb_dom_attr_value_noi(style_attr, &style_len)
        if style_value != NULL and style_len > 0:
            lxb_dom_element_style_parse(element, style_value, style_len)

    # Create a string to hold the serialized styles
    lxb_str = lexbor_str_create()
    if lxb_str == NULL:
        return {}

    # Serialize all element styles to a string
    status = lxb_dom_element_style_serialize_str(element, lxb_str, LXB_DOM_ELEMENT_STYLE_OPT_UNDEF)

    if status != LXB_STATUS_OK or lxb_str.data == NULL:
        lexbor_str_destroy(lxb_str, node.node.owner_document.text, True)
        return {}

    # Decode the serialized styles
    try:
        styles_str = (<bytes>lxb_str.data[:lxb_str.length]).decode(_ENCODING)
    except:
        lexbor_str_destroy(lxb_str, node.node.owner_document.text, True)
        return {}

    lexbor_str_destroy(lxb_str, node.node.owner_document.text, True)

    # Parse the CSS string into a dictionary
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

        # Remove !important suffix if present
        if prop_value.endswith('!important'):
            prop_value = prop_value[:-10].strip()

        if prop_name and prop_value:
            result[prop_name] = prop_value

    return result


def _get_element_styles(LexborNode node):
    """Get all computed styles for a node as a dictionary, including inherited styles.

    This function retrieves all CSS declarations applied to the element,
    including inherited properties from ancestor elements.

    Inheritance follows CSS rules where certain properties (like color, font-*)
    are inherited by default from parent elements.

    Parameters
    ----------
    node : LexborNode
        The node to get styles for.

    Returns
    -------
    dict
        A dictionary of CSS property names to their computed values.
    """
    if node.node == NULL:
        return {}

    if node.node.type != LXB_DOM_NODE_TYPE_ELEMENT:
        return {}

    # Initialize CSS on the parser if not already done
    node.parser._init_css()

    # Collect ancestors from current node up to root (excluding document)
    cdef list ancestors = []
    cdef lxb_dom_node_t *current = node.node.parent
    
    while current != NULL and current.type == LXB_DOM_NODE_TYPE_ELEMENT:
        ancestor_node = LexborNode()
        ancestor_node.node = current
        ancestor_node.parser = node.parser
        ancestors.append(ancestor_node)
        current = current.parent

    # Get own styles for the element
    result = _get_element_own_styles(node)

    # Process ancestors from root to closest parent to build inherited styles
    # This way, closer ancestors override more distant ones
    inherited = {}
    for ancestor in reversed(ancestors):
        ancestor_styles = _get_element_own_styles(ancestor)
        for prop_name, prop_value in ancestor_styles.items():
            # Check if property is inheritable or explicitly set to 'inherit'
            if prop_name in _INHERITED_PROPERTIES:
                inherited[prop_name] = prop_value
            # Handle explicit 'inherit' keyword - property inherits from parent
            elif prop_value == 'inherit':
                # Already inherited, keep it
                pass

    # Merge: inherited styles are base, own styles override
    # Handle explicit 'inherit' keyword
    final_result = {}
    for prop_name, prop_value in result.items():
        if prop_value == 'inherit':
            # Keep the inherited value if available
            if prop_name in inherited:
                final_result[prop_name] = inherited[prop_name]
            # else: No value to inherit, skip the property
        else:
            final_result[prop_name] = prop_value

    # Add inherited properties that weren't overridden
    for prop_name, prop_value in inherited.items():
        if prop_name not in final_result:
            final_result[prop_name] = prop_value

    return final_result
