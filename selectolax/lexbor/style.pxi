# Style/CSSOM support for Lexbor HTML parser
# This module provides access to computed CSS styles for DOM elements

cimport cython


def _get_element_styles(LexborNode node):
    """Get all computed styles for a node as a dictionary.

    This function retrieves all CSS declarations applied to the element
    and returns them as a dictionary with property names as keys and values as strings.

    Parameters
    ----------
    node : LexborNode
        The node to get styles for.

    Returns
    -------
    dict
        A dictionary of CSS property names to their computed values.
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

    # Initialize CSS on the parser if not already done
    node.parser._init_css()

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
    # The format is "property: value; property: value; ..."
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
    # Format: "property: value; property: value"
    result = {}
    if not styles_str:
        return result

    # Split by semicolon and parse each declaration
    for declaration in styles_str.split(';'):
        declaration = declaration.strip()
        if not declaration:
            continue

        # Split by first colon to get property name and value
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
