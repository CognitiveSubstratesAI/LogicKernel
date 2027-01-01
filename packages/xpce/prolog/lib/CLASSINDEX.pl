/*  $Id$

    Creator: pce_make_library_index/1
    Purpose: Provide index of XPCE classes in directory
*/

class(auto_sized_picture, window, 'Window that automatically fits the contents', 'autowin.pl').
class(auto_sized_dialog, dialog, 'Dialog with scroll-bars if the contents are too big', 'autowin.pl').
class(drag_and_drop_dict_item_gesture, drag_and_drop_gesture, 'Drag and drop items from a browser', 'dragdict.pl').
class(drag_and_drop_gesture, gesture, 'Drag and drop command-gesture', 'dragdrop.pl').
class(draw_shape_class, class, 'Handle class-level stuff', 'draw_extend.pl').
class(emacs_tag_item, text_item, '', 'emacs_tags.pl').
class(prolog_terminal, terminal_image, 'Terminal for running a Prolog thread', 'epilog.pl').
class(epilog_window, window, 'Implement an embedded terminal', 'epilog.pl').
class(epilog_report, device, 'Transient bar for messages over the terminal', 'epilog.pl').
class(save_file, file, 'File as a destination (type-check only)', 'file_item.pl').
class(file_item, text_item, 'text_item with file-name completion', 'file_item.pl').
class(directory_item, file_item, '', 'file_item.pl').
class(finder, object, 'Find files on behalf of applications', 'find_file.pl').
class(find_file_dialog, dialog, 'Browse for a file', 'find_file_dialog.pl').
class(finder_look_in_item, directory_item, 'Directory item with favourites', 'find_file_dialog.pl').
class(finder_filter_item, text_item, 'Show file patterns', 'find_file_dialog.pl').
class(passwd_item, text_item, 'text-item for entering a passwd', 'getpass.pl').
class(help_message_window, dialog, 'Window to display <-help_message', 'help_message.pl').
class(help_hyper, hyper, 'Hyper between help-balloon and owner', 'help_message.pl').
class(http_client, socket, 'Client socket for HTTP Protocol', 'http_client.pl').
class(partof_hyper, hyper, '<-to is a part of <-from', 'hyper.pl').
class(mutual_dependency_hyper, hyper, '<-to and <-from depend on each other', 'hyper.pl').
class(change_fragment, fragment, 'Indicate suggested change', 'isocomp.pl').
class(change_editor, view, 'Show change-proposals', 'isocomp.pl').
class(change_frame, frame, 'Entire change-editor application', 'isocomp.pl').
class(editor_list, browser, 'Show relevant editors', 'isocomp.pl').
class(key_binding_browser, tool_pane, 'Browse the key bindings of an object', 'keybinding.pl').
class(key_binding_detail, dialog, 'Details of a key binding', 'keybinding.pl').
class(key_capture_item, text_item, 'Record the key sequence typed', 'keybinding.pl').
class(overlay_toolbar, device, 'Row of small icons in a corner of a window', 'overlay_toolbar.pl').
class(overlay_tool, icon_button, 'Icon on an overlay_toolbar', 'overlay_toolbar.pl').
class(pan_zoom_recogniser, recogniser, 'Wheel and pinch zoom around cursor + left-drag pan', 'pan_zoom.pl').
class(pane_frame, frame, 'Main window holding tools in tabs and panes', 'pane_frame.pl').
class(pane_menu_dialog, tool_dialog, 'Dialog carrying the menu bar of a pane_frame', 'pane_frame.pl').
class(pane_menu_bar, menu_bar, 'Menu bar of a pane_frame', 'pane_frame.pl').
class(pane_popup, popup, 'Popup of a pane_frame menu bar', 'pane_frame.pl').
class(pane_tab_stack, tab_stack, 'Tab stack of the IDE', 'pane_frame.pl').
class(pane_tabbed_window, tabbed_window, 'The tabs of a pane_frame', 'pane_frame.pl').
class(pane_tab, tab_frame, 'Tab of a pane_frame, holding one or more panes', 'pane_frame.pl').
class(pane_status_dialog, dialog, 'Report and prompt bar at the bottom of a pane_frame', 'pane_frame.pl').
class(pane, template, 'Common behaviour of a window in a pane_frame', 'pane_frame.pl').
class(pane_stack, tabbed_window, 'A pane of the IDE that holds its windows in tabs', 'pane_frame.pl').
class(tool_pane, pane_stack, 'A pane of the IDE showing more than one window', 'pane_frame.pl').
class(report_memory, object, 'The last message of a pane', 'pane_frame.pl').
class(password_item, text_item, 'text-item for entering a passwd', 'password_item.pl').
class(arm, template, '(Un)arm objects in a window', 'pce_arm.pl').
class(arrow_item, label_box, 'Extry for viewing/editing an arrow-head', 'pce_arrow_item.pl').
class(cv_text_item, text_item, 'Edit a class variable value as Defaults text', 'pce_class_variable_editor.pl').
class(cv_row, object, 'Editor for a single class variable', 'pce_class_variable_editor.pl').
class(class_variable_help_window, frame, 'Show the manual entry of a class variable', 'pce_class_variable_editor.pl').
class(link_label, label, 'Label that acts as a hyperlink', 'pce_class_variable_editor.pl').
class(class_variable_editor, persistent_frame, 'Edit class variables of GUI objects', 'pce_class_variable_editor.pl').
class(cv_dialog, dialog, 'Tab of the class variable editor', 'pce_class_variable_editor.pl').
class(cv_tabbed_window, tabbed_window, 'Tabs of the class variable editor', 'pce_class_variable_editor.pl').
class(cv_tab_stack, tab_stack, 'Tab stack of the class variable editor', 'pce_class_variable_editor.pl').
class(colour_editor, dialog, 'Edit a colour in the HSV or RGB model', 'pce_colour_editor.pl').
class(colour_wheel, device, 'Select hue and saturation', 'pce_colour_editor.pl').
class(colour_wheel_gesture, gesture, 'Click or drag in a colour wheel', 'pce_colour_editor.pl').
class(colour_palette, device, 'Grid of colours to choose from', 'pce_colour_editor.pl').
class(colour_candidate, dialog_group, 'Show a colour with its name', 'pce_colour_editor.pl').
class(colour_palette_item, dialog_group, 'Item for selecting a colour from a palette', 'pce_colour_item.pl').
class(colour_item, label_box, 'Show a colour and buttons to change it', 'pce_colour_item.pl').
class(ansi_colours_item, label_box, 'Edit the 16 ANSI colours of a terminal', 'pce_colour_item.pl').
class(ansi_colour_swatch, colour_swatch, 'Square showing one of the ANSI colours', 'pce_colour_item.pl').
class(colour_swatch, device, 'Square in a colour', 'pce_colour_item.pl').
class(theme_colour_chooser, frame, 'Select a theme colour', 'pce_colour_item.pl').
class(colour_name_item, text_item, 'Completing item for colour-names', 'pce_colour_item.pl').
class(colour_set_item, colour_palette_item, 'Editor for a set of colours (a palette)', 'pce_colour_item.pl').
class(theme_item, menu, 'Select the colour theme', 'pce_colour_item.pl').
class(pce_config_editor, frame, 'library(pce_config): configuration editor', 'pce_configeditor.pl').
class(pce_config_toc, toc_window, 'Properties hierarchy', 'pce_configeditor.pl').
class(config_bool_item, menu, 'Edit boolean switch', 'pce_configeditor.pl').
class(config_generic_item, text_item, 'Most primitive item', 'pce_configeditor.pl').
class(cursor_item, label_box, 'Select a system cursor', 'pce_cursor_item.pl').
class(cursor_preview, device, 'Area that shows its cursor', 'pce_cursor_item.pl').
class(editable_text, text, 'Editable short graphical text', 'pce_editable_text.pl').
class(filter_item, text_item, 'Filter something as the user types', 'pce_filter_item.pl').
class(float_item, text_item, '', 'pce_float_item.pl').
class(font_family_menu, menu, 'Cycle menu for a font family', 'pce_font_item.pl').
class(font_item, label_box, 'Dialog item for defining a font', 'pce_font_item.pl').
class(theme_font_chooser, frame, 'Select a theme font', 'pce_font_item.pl').
class(pango_families_item, label_box, 'Edit the mapping from generic to Pango families', 'pce_font_item.pl').
class(font_aliases_item, label_box, 'Edit the fonts of the font aliases', 'pce_font_item.pl').
class(grapher, picture, 'Picture showing graph', 'pce_grapher.pl').
class(graph_node, device, 'Node in a graph', 'pce_grapher.pl').
class(graph_connection, tagged_connection, 'Connection between two nodes', 'pce_grapher.pl').
class(graphical_browser, window, 'List-browser for graphicals', 'pce_graphical_browser.pl').
class(helper, sheet, 'Helper toplevel', 'pce_helper.pl').
class(hlp_fragment, fragment, 'Help fragment', 'pce_helper.pl').
class(hlp_header, hlp_fragment, 'Header in help-file', 'pce_helper.pl').
class(hlp_buffer, text_buffer, 'Help text-buffer', 'pce_helper.pl').
class(hlp_editor, editor, 'Simple hyper-text editor', 'pce_helper.pl').
class(hlp_frame, frame, 'Frame holding help-editor', 'pce_helper.pl').
class(history, object, 'Manage a location history', 'pce_history.pl').
class(timed_click_gesture, click_gesture, 'Click gesture that cancels', 'pce_history.pl').
class(timed_popup_gesture, popup_gesture, 'Complement timed_click_gesture', 'pce_history.pl').
class(man_html_card, doc_window, 'Render HTML chunk for a selected manual entry', 'pce_html_manual.pl').
class(icon_button, figure, 'Small picture that does something when clicked', 'pce_icon_button.pl').
class(identifier_item, text_item, 'Item for non-empty, canonicalised word', 'pce_identifier_item.pl').
class(image_browser, window, 'Browser for image files', 'pce_image_browser.pl').
class(image_browser_file_item, device, '', 'pce_image_browser.pl').
class(image_item, label_box, 'Display and browse for an image', 'pce_image_item.pl').
class(labelled_group, dialog_group, 'Dialog items with a label above them', 'pce_labelled_group.pl').
class(confirm_open_frames, dialog, 'Act on open frames', 'pce_openframes.pl').
class(pin_button, bitmap, 'Toggle whether a tool may be reused', 'pce_pin_button.pl').
class(progress_bar, label_box, 'Show progress to the user', 'pce_progress.pl').
class(listening_progress_bar, progress_bar, 'Progress bar listening to broadcast messages', 'pce_progress.pl').
class(progress_dialog, dialog, 'Dialog for monitoring progress', 'pce_progress.pl').
class(reporter, label, 'Label for reporting', 'pce_report.pl').
class(report_dialog, dialog, 'Dialog window holding reporter', 'pce_report.pl').
class(select_set_item, dialog_group, 'Select objects from a set', 'pce_select_set_item.pl').
class(set_item, dialog_group, 'Edit a set of values', 'pce_set_item.pl').
class(style_item, label_box, 'Show a style and a button to edit it', 'pce_style_item.pl').
class(style_sample, device, 'Sample text in a style', 'pce_style_item.pl').
class(line_decoration_item, label_box, 'Edit an underline or strikethrough', 'pce_style_item.pl').
class(style_editor, dialog, 'Edit the attributes of a style', 'pce_style_item.pl').
class(symbol_picker, tool_pane, 'Pick a Unicode symbol from a code range', 'pce_symbol_picker.pl').
class(picker_cell, text, 'Clickable row of symbols', 'pce_symbol_picker.pl').
class(sp_live_text_item, text_item, 'text_item that fires its message on each keystroke', 'pce_symbol_picker.pl').
class(tagged_connection, connection, 'Connection with centered tag', 'pce_tagged_connection.pl').
class(template, object, 'use_class_template/1 super-class', 'pce_template.pl').
class(text_look_item, dialog_group, 'Edit the colours and style of text', 'pce_theme_editor.pl').
class(look_sample, device, 'Show a text in a look', 'pce_theme_editor.pl').
class(theme_detail, dialog, 'Details of a setting of the theme editor', 'pce_theme_editor.pl').
class(theme_editor, persistent_frame, 'Edit a colour theme', 'pce_theme_editor.pl').
class(tick_box, menu, 'Simple boolean tick-box', 'pce_tick_box.pl').
class(toc_window, window, 'Window for table-of-contents', 'pce_toc.pl').
class(toc_tree, tree, 'Tree to display table-of-contents', 'pce_toc.pl').
class(toc_node, node, 'Node for the table-of-contents package', 'pce_toc.pl').
class(toc_image, device, 'TOC node object', 'pce_toc.pl').
class(toc_folder, toc_node, 'TOC folder object', 'pce_toc.pl').
class(toc_file, toc_node, 'TOC file object', 'pce_toc.pl').
class(pce_unclip_window, window, '', 'pce_unclip.pl').
class(xref_tool, tool_pane, 'GUI for the Prolog cross-referencer', 'pce_xref.pl').
class(xref_workspace_tabs, tabbed_window, 'Workspaces of the cross-referencer', 'pce_xref.pl').
class(xref_depgraph, xdot_window, 'Workspace showing the dependencies between files', 'pce_xref.pl').
class(xref_structure, call_graph_window, 'Workspace showing the internal structure of a file', 'pce_xref.pl').
class(xref_filter_dialog, dialog, 'Show filter options', 'pce_xref.pl').
class(xref_browser_tabs, tabbed_window, 'Browsers of the cross-referencer', 'pce_xref.pl').
class(xref_file_tree, toc_window, 'Show loaded files as a tree', 'pce_xref.pl').
class(prolog_directory_node, toc_folder, 'Represent a directory', 'pce_xref.pl').
class(prolog_file_node, toc_file, 'Represent a file', 'pce_xref.pl').
class(prolog_file_info, window, 'Show information on File', 'pce_xref.pl').
class(xref_predicate_text, text, 'Text representing a predicate', 'pce_xref.pl').
class(xref_file_text, text, 'Represent a file-name', 'pce_xref.pl').
class(xref_directory_text, text, 'Represent a directory-name', 'pce_xref.pl').
class(xref_imported_by, figure, 'Indicate import of callable into file', 'pce_xref.pl').
class(xref_graphical_list, figure, 'Show list of exports to files', 'pce_xref.pl').
class(xref_predicate_browser, browser, 'Show the predicates of the loaded files', 'pce_xref.pl').
class(xref_predicate_dict_item, dict_item, 'Represent a Prolog predicate', 'pce_xref.pl').
class(xref_view, view, 'View with additional facilities for formatting', 'pce_xref.pl').
class(xref_disambiguate_import_dialog, auto_sized_dialog, 'Prompt for alternative sources', 'pce_xref.pl').
class(persistent_frame, frame, 'Frame remembering location', 'persistent_frame.pl').
class(print_graphics, template, 'Template defining ->print', 'print_graphics.pl').
class(prolog_predicate, object, 'Represent a Prolog predicate', 'prolog_predicate.pl').
class(prolog_predicate_tool, tool_pane, 'Provide information about a predicate', 'prolog_predicate.pl').
class(prolog_predicate_info_window, window, 'Show table with general properties of predicate', 'prolog_predicate.pl').
class(source_location_text, text, 'Indicate a source location', 'prolog_predicate.pl').
class(prolog_predicate_item, text_item, 'Item for entering a Prolog predicate', 'prolog_predicate_item.pl').
class(scaled_bitmap, bitmap, 'Bitmap that scales its image', 'scaledbitmap.pl').
class(splash_screen, auto_sized_picture, 'Show splash window', 'splash_screen.pl').
class(splash_map, object, 'Area in splash screen', 'splash_screen.pl').
class(prolog_ide, application, 'Prolog IDE application', 'swi_ide.pl').
class(tab_frame, tab, 'Tab holding a tiled hierarchy of windows', 'tab_frame.pl').
class(tile_gap, box, 'Space between the windows of a tab_frame', 'tab_frame.pl').
class(tab_drop_ghost, device, 'Label of the tab a drop would make', 'tab_frame.pl').
class(pane_handle, icon_button, 'Small picture in the corner of a pane, acting on it', 'tab_frame.pl').
class(split_handle, pane_handle, 'Grip to drag a window onto another one', 'tab_frame.pl').
class(split_handle_gesture, drag_and_drop_gesture, 'Drag a window by its grip', 'tab_frame.pl').
class(split_move, object, 'Moving a window to a place picked with the pointer', 'tab_frame.pl').
class(tile_resize_gesture, gesture, 'Resize tiles by dragging the gap between them', 'tab_frame.pl').
class(tabbed_window, dialog, 'Resizeable window holding set of tabs', 'tabbed_window.pl').
class(tab_label_item, text_item, 'Editor over the label of a tab', 'tabbed_window.pl').
class(window_tab, tab, 'Tab displaying a window', 'tabbed_window.pl').
class(tab_move_gesture, gesture, 'Drag a tab label to put the tab somewhere else', 'tabbed_window.pl').
class(window_tab_frame, frame, 'Temporary frame for an untabbed window', 'tabbed_window.pl').
class(tabular, device, 'Device with associated table <-layout_manager', 'tabular.pl').
class(tabular_table, table, 'The layout manager class tabular', 'tabular.pl').
class(toc_directory, toc_folder, 'Represent a directory', 'toc_filesystem.pl').
class(toc_roots, toc_folder, 'Virtual root above the file system roots', 'toc_filesystem.pl').
class(toc_filesystem, toc_window, 'Table-of-content based on directories', 'toc_filesystem.pl').
class(tool_bar, dialog_group, 'Row of buttons', 'toolbar.pl').
class(tool_button, button, 'Button for a tool_bar', 'toolbar.pl').
class(tool_status_button, tool_button, 'A tool button representing two states', 'toolbar.pl').
class(tool_dialog, dialog, 'Dialog for menu-bar and toolbar', 'toolbar.pl').
class(url_image, image, 'Image whose source comes from a URL', 'url_image.pl').
class(xdot, figure, 'graphviz xdot output rendered as an XPCE figure', 'xdot.pl').
class(xdot_group, figure, 'Common base for xdot_node and xdot_edge', 'xdot.pl').
class(xdot_node, xdot_group, 'Group of xpce graphicals for one graphviz node', 'xdot.pl').
class(xdot_edge, xdot_group, 'Group of xpce graphicals for one graphviz edge', 'xdot.pl').
class(graphviz_figure, xdot, 'Graph of XPCE graphicals laid out by graphviz', 'xdot.pl').
class(graphviz_node, xdot_node, 'Node of a graphviz_figure: the graphicals in it', 'xdot.pl').
class(graphviz_move_gesture, gesture, 'Move a graphviz_node or click it', 'xdot.pl').
class(graphviz_cluster, xdot_node, 'Cluster of a graphviz_figure: a frame around nodes', 'xdot.pl').
class(graphviz_edge, xdot_edge, 'Edge of a graphviz_figure, routed by graphviz', 'xdot.pl').
class(xdot_window, picture, 'Pan/zoom viewer for graphviz xdot output', 'xdot.pl').
class(graph_search_item, device, 'Search field of an xdot_window', 'xdot.pl').
class(graph_search_text_item, text_item, 'Text item that searches on every key', 'xdot.pl').
